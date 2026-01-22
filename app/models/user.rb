# frozen_string_literal: true

# == Schema Information
#
# Table name: users
#
#  id                     :bigint           not null, primary key
#  email                  :string           not null
#  encrypted_password     :string           not null
#  full_name              :string           not null
#  nik_encrypted          :text                                 # NIK encrypted with ActiveRecord::Encryption
#  phone_encrypted        :text                                 # Phone encrypted
#  address_encrypted      :text                                 # Address encrypted
#  role                   :integer          default("admin")
#  party_unit_id          :bigint
#  reset_password_token   :string
#  reset_password_sent_at :datetime
#  remember_created_at    :datetime
#  sign_in_count          :integer          default(0), not null
#  current_sign_in_at     :datetime
#  last_sign_in_at        :datetime
#  current_sign_in_ip     :string
#  last_sign_in_ip        :string
#  failed_attempts        :integer          default(0), not null
#  unlock_token           :string
#  locked_at              :datetime
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#

class User < ApplicationRecord
  # Devise modules - using user_id for authentication
  devise :database_authenticatable,
         :recoverable,
         :rememberable,
         :trackable,
         :lockable,
         :timeoutable,
         timeout_in: 30.minutes,
         lock_strategy: :failed_attempts,
         unlock_strategy: :time,
         maximum_attempts: 5,
         unlock_in: 1.hour,
         authentication_keys: [:user_id]

  # ActiveRecord Encryption for sensitive fields
  encrypts :nik_encrypted, :phone_encrypted, :address_encrypted, deterministic: false

  # Enums - RBAC Role Structure
  # Hierarchy: super_admin > ketua_umum > sekretariat_pusat > admin > pengurus_inti > pengurus > staff
  # DPP-only roles: super_admin, ketua_umum, sekretariat_pusat
  # Per-level roles: admin, pengurus_inti, pengurus, staff
  enum :role, {
    super_admin: 0,        # DPP only - full access to everything
    ketua_umum: 1,         # DPP only - view all levels (read-only management)
    sekretariat_pusat: 2,  # DPP only - manage all levels down
    admin: 3,              # Each level - manage own level and below
    pengurus_inti: 4,      # Core committee
    pengurus: 5,           # Regular committee
    staff: 6               # Operational staff
  }, prefix: true

  # Associations
  belongs_to :party_unit, optional: true
  has_many :registered_members, class_name: 'Member', foreign_key: :registered_by_id, dependent: :nullify
  has_many :uploaded_documents, class_name: 'Document', foreign_key: :uploaded_by_id, dependent: :nullify
  has_many :audit_logs, dependent: :destroy
  has_many :notifications, dependent: :destroy
  has_many :triggered_notifications, class_name: 'Notification', foreign_key: :actor_id, dependent: :nullify

  # Validations
  validates :user_id, presence: true, uniqueness: true
  validates :full_name, presence: true
  validates :role, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :whatsapp_number, format: { with: /\A\+?[0-9]{10,15}\z/ }, allow_blank: true

  # Callbacks
  before_validation :generate_user_id, on: :create
  before_create :generate_random_password
  after_create :log_creation

  # Scopes
  scope :active, -> { where(locked_at: nil) }
  scope :locked, -> { where.not(locked_at: nil) }
  scope :by_role, ->(role) { where(role: role) }

  # Instance methods
  def display_name
    full_name
  end

  # Check if user can VIEW a unit (read-only access)
  def can_view_unit?(unit)
    return true if super_admin? || ketua_umum? || sekretariat_pusat? # DPP management can view all
    return false if party_unit.nil?

    # Can always view own unit
    return true if party_unit.id == unit.id

    # Admin can view own unit and descendants
    return true if admin? && is_ancestor_of?(unit)

    false
  end

  # Check if user can MANAGE a unit (write access)
  def can_manage_unit?(unit)
    # Super Admin and Sekretariat Pusat can manage everything
    return true if super_admin? || sekretariat_pusat?

    # Ketua Umum is VIEW-ONLY - cannot manage
    return false if ketua_umum?

    return false if party_unit.nil?

    # 1. Can manage own unit if role is at least pengurus
    return admin? || pengurus_inti? || pengurus? if party_unit.id == unit.id

    # 2. Admin and Pengurus Inti can manage descendant units (downward only)
    return is_ancestor_of?(unit) if admin? || pengurus_inti?

    false
  end

  # Helper: check if user's unit is ancestor of given unit
  def is_ancestor_of?(unit)
    return false if party_unit.nil?

    unit.ancestor_ids.include?(party_unit.id)
  end

  def can_create_member_for?(unit)
    # Member creation follows same rules as unit management
    can_manage_unit?(unit)
  end

  def can_request_sk?(unit)
    # User can request SK for their own unit
    return false if party_unit.nil?

    party_unit.id == unit.id
  end

  def can_manage_sk_requests?
    return false if party_unit.nil?

    # DPP manages SK for DPW and DPD
    return true if party_unit.unit_type_dpp? && (super_admin? || sekretariat_pusat? || admin?)

    # DPW manages SK for DPC
    return true if party_unit.unit_type_dpw? && (admin? || pengurus_inti?)

    false
  end

  def unlock_access!
    update(failed_attempts: 0, locked_at: nil)
  end

  # Convenience methods for role checking
  def super_admin?
    role_super_admin?
  end

  def ketua_umum?
    role_ketua_umum?
  end

  def sekretariat_pusat?
    role_sekretariat_pusat?
  end

  def admin?
    role_admin?
  end

  def pengurus_inti?
    role_pengurus_inti?
  end

  def pengurus?
    role_pengurus?
  end

  def staff?
    role_staff?
  end

  # Check if this is a DPP-only role
  def dpp_only_role?
    super_admin? || ketua_umum? || sekretariat_pusat?
  end

  # Check if user has admin-level access (full management capability)
  def admin_access?
    super_admin? || sekretariat_pusat?
  end

  # Check if user has view-all access (can see all levels)
  def view_all_access?
    super_admin? || ketua_umum? || sekretariat_pusat?
  end

  # Legacy method for backward compatibility with navbar
  # Users who can manage other users
  def manager?
    super_admin? || sekretariat_pusat? || admin?
  end

  def initials
    full_name.split.map(&:first).join.upcase[0..1]
  end

  # Get generated password (only available during creation)
  attr_accessor :generated_password

  # Change password method
  def change_password!(old_password, new_password)
    return false unless valid_password?(old_password)

    update(password: new_password, password_confirmation: new_password)
  end

  # Override email_required? for Devise
  def email_required?
    false
  end

  # Override email_changed? for Devise
  def email_changed?
    false
  end

  private

  def generate_user_id
    return if user_id.present?

    # Username generation will be handled by UsernameGeneratorService
    # for hierarchical user creation. For now, use simple pattern.
    # Format: [ROLE_PREFIX]-[SEQUENCE]
    prefix = case role
             when 'super_admin' then 'SADM'
             when 'ketua_umum' then 'KU'
             when 'sekretariat_pusat' then 'SEKPUS'
             when 'admin' then 'ADM'
             when 'pengurus_inti' then 'PI'
             when 'pengurus' then 'PNG'
             else 'STF'
             end

    # If party_unit exists, we'll use region-based pattern
    if party_unit.present?
      # This will be replaced by UsernameGeneratorService
      # For now, just set a placeholder
      self.user_id = "TEMP-#{SecureRandom.hex(4)}"
    else
      # For users without party_unit (e.g., system super_admin)
      last_user = User.where('user_id LIKE ?', "#{prefix}%").order(user_id: :desc).first
      next_number = if last_user
                      last_user.user_id.gsub(/\D/, '').to_i + 1
                    else
                      1
                    end

      self.user_id = "#{prefix}#{next_number.to_s.rjust(5, '0')}"
    end
  end

  def generate_random_password
    # Skip if password is already set (e.g. from UserCreationService)
    return if password.present?

    # Generate random password: 2 uppercase, 2 lowercase, 2 digits, 2 special chars
    uppercase = Array('A'..'Z').sample(2).join
    lowercase = Array('a'..'z').sample(2).join
    digits = Array('0'..'9').sample(2).join
    special = ['!', '@', '#', '$', '%'].sample(2).join

    # Combine and shuffle
    password = (uppercase + lowercase + digits + special).chars.shuffle.join

    # Store for later retrieval (only available during creation)
    self.generated_password = password
    self.password = password
    self.password_confirmation = password
  end

  def log_creation
    AuditLog.log_action(
      action: 'create',
      resource_type: 'User',
      resource_id: id,
      user: self,
      change_data: { user_id: user_id, full_name: full_name }
    )
  end
end
