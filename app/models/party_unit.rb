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
  belongs_to :kepengurusan_filled_by, class_name: 'PartyUnit', optional: true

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

  # Core required positions (Ketua, Sekretaris, Bendahara)
  CORE_POSITIONS = %w[Ketua Sekretaris Bendahara].freeze

  def minimum_member_requirement
    # Minimum: Ketua, Sekretaris, Bendahara (3 positions)
    3
  end

  def maximum_member_requirement
    case unit_type.to_sym
    when :dpp then 7
    when :dpw then 7   # Ketua + 2 Wakil Ketua + Sekretaris + Wakil Sekretaris + Bendahara + Wakil Bendahara
    when :dpd then 5   # Ketua + Sekretaris + Wakil Sekretaris + Bendahara + Wakil Bendahara
    when :dpc then 3   # Ketua + Sekretaris + Bendahara only
    else 3
    end
  end

  # Core positions that must be filled
  def core_positions
    CORE_POSITIONS
  end

  # Available additional positions based on unit type
  def available_additional_positions
    case unit_type.to_sym
    when :dpc
      [] # No additional positions for DPC
    when :dpd
      # DPD: can add 1 Wakil Sekretaris + 1 Wakil Bendahara (total 5)
      ['Wakil Sekretaris', 'Wakil Bendahara']
    when :dpw, :dpp
      # DPW/DPP: can add 2 Wakil Ketua + 1 Wakil Sekretaris + 1 Wakil Bendahara (total 7)
      ['Wakil Ketua 1', 'Wakil Ketua 2', 'Wakil Sekretaris', 'Wakil Bendahara']
    else
      []
    end
  end

  # Get positions that can still be added
  def remaining_available_positions
    current_positions = members.pluck(:position)
    available_additional_positions.reject { |pos| current_positions.include?(pos) }
  end

  def minimum_women_requirement
    # Implementasi persyaratan spesifik:
    # 3 anggota -> min 1 perempuan
    # 4-6 anggota -> min 2 perempuan
    # 7 anggota -> min 3 perempuan
    current_member_count = members.count
    return 0 if current_member_count.zero?

    case current_member_count
    when 1..3 then 1
    when 4..6 then 2
    else 3
    end
  end

  def women_quota_met?
    women_count = members.where(gender: :female).count
    women_count >= minimum_women_requirement
  end

  # Check if kepengurusan (leadership structure) is complete
  # Requires: all core positions filled (KSB) + women quota met
  def kepengurusan_complete?
    # Check if all core positions (KSB) are filled
    ksb_filled = CORE_POSITIONS.all? { |pos| members.exists?(position: pos) }
    return false unless ksb_filled

    # Check women quota
    women_quota_met?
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

  # Get Person in Charge (PJ) WhatsApp number
  def pj_whatsapp_number
    # 1. Look for users with whatsapp_number
    u = users.where.not(whatsapp_number: [nil, '']).first
    return u.whatsapp_number if u

    # 2. Look for Ketua's phone
    ketua = members.find_by(position: 'Ketua')
    return ketua.phone if ketua&.phone.present?

    # 3. Look for Sekretaris's phone
    sec = members.find_by(position: 'Sekretaris')
    return sec.phone if sec&.phone.present?

    nil
  end

  # Get Representative Name (Ketua or first user)
  def representative_name
    ketua = members.find_by(position: 'Ketua')
    return ketua.full_name if ketua

    users.first&.full_name || name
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
