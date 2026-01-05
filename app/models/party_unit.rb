# frozen_string_literal: true

# == Schema Information
#
# Table name: party_units
#
#  id                  :bigint           not null, primary key
#  name                :string           not null              # Nama unit partai
#  unit_type           :integer          not null              # 0=DPP, 1=DPW, 2=DPD, 3=DPC
#  region_code         :string                                 # Kode wilayah untuk link ke regions
#  region_id           :bigint                                 # Foreign key ke regions
#  parent_id           :bigint                                 # Parent unit (self-referential)
#  ancestry            :string                                 # Ancestry path for hierarchy
#  ancestry_depth      :integer          default(0), not null  # Cached depth
#  status              :integer          default("draft")      # 0=draft, 1=submitted, 2=verified, 3=rejected
#  target_member_count :integer                                # Target jumlah anggota
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#

class PartyUnit < ApplicationRecord
  # Ancestry gem for hierarchy
  has_ancestry orphan_strategy: :restrict, cache_depth: true

  # Enums
  enum :unit_type, {
    dpp: 0,   # Dewan Pimpinan Pusat
    dpw: 1,   # Dewan Pimpinan Wilayah (Provinsi)
    dpd: 2,   # Dewan Pimpinan Daerah (Kab/Kota)
    dpc: 3    # Dewan Pimpinan Cabang (Kecamatan)
  }, prefix: true

  enum :status, {
    draft: 0,
    submitted: 1,
    verified: 2,
    rejected: 3
  }, prefix: true

  enum :sk_status, {
    no_sk: 0,                # Belum ada SK
    sk_requested: 1,         # SK sudah direquest
    sk_blank_generated: 2,   # SK blank sudah digenerate
    sk_uploaded: 3,          # SK signed sudah diupload
    sk_approved: 4           # SK sudah diapprove
  }, prefix: true

  # Associations
  belongs_to :region, optional: true
  has_many :users, dependent: :restrict_with_error
  has_many :members, dependent: :destroy
  has_many :documents, dependent: :destroy
  has_one :statistic, class_name: 'UnitStatistic', dependent: :destroy
  belongs_to :setup_completed_by, class_name: 'User', optional: true
  has_many :sk_requests, dependent: :destroy

  # Digital Approval Assets
  has_one_attached :signature_image # Tanda Tangan Ketua
  has_one_attached :stamp_image     # Stempel Unit
  has_one_attached :signed_sk       # SK yang sudah ditandatangani basah

  # Validations
  validates :name, presence: true
  validates :unit_type, presence: true
  validates :status, presence: true
  validates :target_member_count, numericality: { greater_than: 0 }, allow_nil: true

  # Validate hierarchy
  validate :validate_hierarchy_consistency

  # Callbacks
  after_create :create_statistic_record

  # Scopes
  scope :by_unit_type, ->(type) { where(unit_type: type) }
  scope :verified, -> { where(status: :verified) }
  scope :pending_verification, -> { where(status: :submitted) }

  # Instance methods
  def minimum_member_requirement
    # Minimum: Ketua, Sekretaris, Bendahara (3 positions)
    3
  end

  def maximum_member_requirement
    case unit_type.to_sym
    when :dpp then 7
    when :dpw then 7
    when :dpd then 5
    when :dpc then 3
    else 7
    end
  end

  def minimum_women_requirement
    # 30% dari total members saat ini, di-ceiling
    # 3 members = 1 woman (0.9 → 1)
    # 4 members = 2 women (1.2 → 2)
    # 5 members = 2 women (1.5 → 2)
    current_member_count = members.count
    return 1 if current_member_count < 3 # Always at least 1 if there are members

    (current_member_count * 0.3).ceil
  end

  def women_quota_met?
    women_count = members.where(gender: :female).count
    women_count >= minimum_women_requirement
  end

  def readiness_score
    statistic&.readiness_percentage || 0.0
  end

  def member_count
    statistic&.total_members || 0
  end

  def readiness_percentage
    statistic&.readiness_percentage || 0.0
  end

  # Create a child unit under this parent
  # Example: dpw.create_child_unit!(name: "DPD Bogor", region_code: "3271", unit_type: :dpd)
  def create_child_unit!(attributes = {})
    raise ArgumentError, 'Cannot create child for DPC (lowest level)' if unit_type_dpc?

    child_type = next_level_unit_type
    raise ArgumentError, 'Invalid unit type progression' if child_type.nil?

    child = children.build(attributes.merge(
                             unit_type: child_type,
                             parent: self,
                             status: :draft
                           ))

    child.save!
    child
  end

  # Check if unit meets all requirements for verification
  def ready_for_verification?
    return false if status_verified? # Already verified
    return false unless status_submitted? # Must be submitted first

    # Check all requirements
    members_count_met? &&
      women_quota_met? &&
      documents_complete? &&
      children_all_verified?
  end

  # Get the next level unit type in hierarchy
  def next_level_unit_type
    case unit_type.to_sym
    when :dpp then :dpw
    when :dpw then :dpd
    when :dpd then :dpc
    else nil
    end
  end

  # Check if member count requirement is met
  def members_count_met?
    members.count >= minimum_member_requirement
  end

  # Alias for consistency
  def members_complete?
    members_count_met?
  end

  # Check if document requirements are complete
  def documents_complete?
    required_types = Document.required_types_for(self)

    # Get approved document types for this unit
    approved_types = documents.approved.pluck(:document_type).map(&:to_sym)

    # Check if all required types are present in approved types
    (required_types - approved_types).empty?
  end

  # Check if all children are verified (for parent units)
  def children_all_verified?
    return true if unit_type_dpc? # DPC has no children
    return true if children.empty? # No children yet

    children.all?(&:status_verified?)
  end

  # Submit unit for verification
  def submit_for_verification!
    raise 'Cannot submit: member count not met' unless members_count_met?
    raise 'Cannot submit: women quota not met' unless women_quota_met?
    raise 'Cannot submit: documents incomplete' unless documents_complete?

    update!(status: :submitted)
  end

  # Verify this unit (admin action)
  def verify!
    raise 'Cannot verify: not submitted' unless status_submitted?
    raise 'Cannot verify: requirements not met' unless ready_for_verification?

    update!(status: :verified)
  end

  # Reject this unit with reason
  def reject!(reason = nil)
    update!(status: :rejected)
    # TODO: Add rejection reason to audit log
    AuditLog.create!(
      action: 'reject',
      resource_type: 'PartyUnit',
      resource_id: id,
      change_data: { reason: reason }
    )
  end

  # Setup tracking methods
  def setup_completed?
    setup_completed_at.present?
  end

  def can_setup?
    !setup_completed? || unit_type_dpc?
  end

  def setup_requires_confirmation?
    setup_completed? && !unit_type_dpc?
  end

  private

  def validate_hierarchy_consistency
    return if parent.nil?

    # DPP tidak boleh punya parent
    errors.add(:parent, 'DPP tidak boleh memiliki parent') if unit_type_dpp? && parent.present?

    # DPW parent harus DPP
    errors.add(:parent, 'DPW harus di bawah DPP') if unit_type_dpw? && !parent.unit_type_dpp?

    # DPD parent harus DPW
    errors.add(:parent, 'DPD harus di bawah DPW') if unit_type_dpd? && !parent.unit_type_dpw?

    # DPC parent harus DPD
    return unless unit_type_dpc? && !parent.unit_type_dpd?

    errors.add(:parent, 'DPC harus di bawah DPD')
  end

  def create_statistic_record
    create_statistic! unless statistic.present?
  end
end
