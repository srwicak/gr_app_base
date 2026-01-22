# frozen_string_literal: true

# == Schema Information
#
# Table name: documents
#
#  id             :bigint           not null, primary key
#  name           :string           not null
#  category       :string           not null              # sk_kepengurusan, domisili, rekening
#  document_type  :integer          not null              # Custom enum per tingkatan
#  status         :integer          default("pending")    # 0=pending, 1=approved, 2=rejected
#  valid_until    :date                                   # Masa berlaku dokumen
#  party_unit_id  :bigint           not null
#  uploaded_by_id :bigint
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#

class Document < ApplicationRecord
  # ActiveStorage attachment
  has_one_attached :file

  # Enums
  # Enums
  enum :status, {
    pending: 0,
    approved: 1,
    rejected: 2
  }, prefix: true

  # Tipe dokumen spesifik - Updated for official Kemenkumham requirements
  enum :document_type, {
    # Umum / Administrative
    sk_kepengurusan: 0,
    sk_domisili: 1,
    bukti_rekening: 2,
    ktp_pengurus: 3,
    surat_permohonan: 4,
    akta_notaris: 5,
    ad_art: 6,
    lambang_partai: 7,
    bukti_pnbp: 8,
    surat_sewa_kantor: 9,
    foto_kantor: 10,
    sk_terdaftar_kesbangpol: 11,
    # New types for official requirements
    surat_pernyataan_bermaterai: 12,
    bukti_kantor_tetap: 13,
    skt_bakesbangpol_provinsi: 14,
    skt_kemenkumham: 15,
    skt_bakesbangpol_kabkota: 16,
    bukti_struktur_lengkap: 17,
    other: 99
  }, prefix: true

  # Categories (string enum) - mapped from document_types for grouping
  CATEGORIES = {
    'legalitas' => %w[sk_kepengurusan sk_terdaftar_kesbangpol akta_notaris ad_art surat_permohonan],
    'kantor' => %w[sk_domisili surat_sewa_kantor foto_kantor],
    'keuangan' => %w[bukti_rekening bukti_pnbp],
    'identitas' => %w[ktp_pengurus lambang_partai],
    'lainnya' => %w[other]
  }.freeze

  # Official Kemenkumham requirements per unit level
  REQUIRED_DOCUMENTS = {
    dpp: %i[
      sk_kepengurusan surat_pernyataan_bermaterai ktp_pengurus
      sk_domisili bukti_kantor_tetap lambang_partai
      surat_permohonan akta_notaris bukti_rekening bukti_struktur_lengkap
    ], # 10 dokumen
    dpw: %i[
      sk_kepengurusan surat_pernyataan_bermaterai ktp_pengurus
      skt_bakesbangpol_provinsi skt_kemenkumham sk_domisili bukti_kantor_tetap
    ], # 7 dokumen
    dpd: %i[
      sk_kepengurusan surat_pernyataan_bermaterai ktp_pengurus
      skt_bakesbangpol_kabkota sk_domisili bukti_kantor_tetap
    ], # 6 dokumen
    dpc: %i[
      sk_kepengurusan surat_pernyataan_bermaterai ktp_pengurus sk_domisili
    ] # 4 dokumen
  }.freeze

  # Associations
  belongs_to :party_unit
  belongs_to :uploaded_by, class_name: 'User', optional: true
  belongs_to :validated_by, class_name: 'User', optional: true

  # Validations
  validates :name, presence: true
  validates :name, presence: true
  validates :category, presence: true
  validates :document_type, presence: true
  validates :status, presence: true
  validate :validate_file_attached
  validate :validate_file_content_type
  validate :validate_file_size
  validate :validate_expiry_date

  # Callbacks
  after_commit :enqueue_stats_update, on: %i[create update destroy]
  after_create :log_upload

  # Scopes
  scope :approved, -> { where(status: :approved) }
  scope :pending, -> { where(status: :pending) }
  scope :rejected, -> { where(status: :rejected) }
  scope :by_category, ->(category) { where(category: category) }
  scope :by_type, ->(type) { where(document_type: type) }
  scope :expiring_soon, -> { where('valid_until <= ?', 30.days.from_now) }
  scope :expired, -> { where('valid_until < ?', Date.current) }
  scope :validated, -> { where(is_manually_validated: true) }
  scope :not_validated, -> { where(is_manually_validated: false) }

  # Class methods
  def self.required_types_for(party_unit)
    REQUIRED_DOCUMENTS[party_unit.unit_type.to_sym] || []
  end

  def self.category_for_type(doc_type)
    CATEGORIES.find { |_, types| types.include?(doc_type.to_s) }&.first || 'lainnya'
  end

  # Instance methods
  def expired?
    valid_until.present? && valid_until < Date.current
  end

  def expiring_soon?
    valid_until.present? && valid_until <= 30.days.from_now && !expired?
  end

  def file_size_human
    return 'N/A' unless file.attached?

    number_to_human_size(file.byte_size)
  end

  def approve!
    update!(status: :approved)
  end

  def reject!
    update!(status: :rejected)
  end

  # Manual validation by parent unit
  def validate_manually!(user, notes = nil)
    update!(
      status: :approved,
      validated_by: user,
      validated_at: Time.current,
      validation_notes: notes,
      is_manually_validated: true
    )
  end

  def invalidate_validation!
    update!(
      status: :pending,
      validated_by: nil,
      validated_at: nil,
      validation_notes: nil,
      is_manually_validated: false
    )
  end

  def manually_validated?
    is_manually_validated == true
  end

  private

  def validate_file_attached
    errors.add(:file, 'harus dilampirkan') unless file.attached?
  end

  def validate_file_content_type
    return unless file.attached?

    # Using both content_type and checking extension for extra safety if needed,
    # but content_type is standard for ActiveStorage
    allowed_types = %w[application/pdf image/jpeg image/png image/jpg]
    return if allowed_types.include?(file.content_type)

    errors.add(:file, 'harus berupa PDF atau Gambar (JPG, PNG)')
  end

  def validate_file_size
    return unless file.attached?

    return unless file.blob.byte_size > 2.megabytes

    errors.add(:file, 'ukuran maksimal adalah 2MB')
  end

  def validate_expiry_date
    return unless valid_until.present?

    return unless valid_until < Date.current

    errors.add(:valid_until, 'tidak boleh di masa lalu')
  end

  def enqueue_stats_update
    # Enqueue background job for async stats update
    UpdateUnitStatsJob.perform_later(party_unit_id) if party_unit_id.present?
  end

  def log_upload
    AuditLog.create!(
      action: 'create',
      resource_type: 'Document',
      resource_id: id,
      user: uploaded_by,
      change_data: { name: name, category: category }
    )
  end

  def number_to_human_size(size)
    units = %w[B KB MB GB TB]
    return "#{size} B" if size < 1024

    exp = (Math.log(size) / Math.log(1024)).to_i
    exp = [exp, units.length - 1].min

    format('%.2f %s', size.to_f / (1024**exp), units[exp])
  end
end
