# frozen_string_literal: true

# Service for bulk creation of users for all direct child party units
# Implements one-time setup with password confirmation for retries

class BulkUserSetupService
  attr_reader :creator, :child_users_data, :created_users, :errors

  def initialize(creator:, child_users_data:, confirmation_password: nil)
    @creator = creator
    @child_users_data = child_users_data # Array of { party_unit_id, full_name, whatsapp_number, role }
    @confirmation_password = confirmation_password
    @created_users = []
    @errors = []
  end

  # Class method for convenience
  def self.call(creator:, child_users_data:, confirmation_password: nil)
    new(creator: creator, child_users_data: child_users_data, confirmation_password: confirmation_password).call
  end

  def call
    return false unless valid?

    ActiveRecord::Base.transaction do
      create_users
      mark_setup_complete
    end

    true
  rescue StandardError => e
    @errors << "Setup failed: #{e.message}"
    false
  end

  # Get summary of created users with credentials
  def summary
    @created_users.map do |user|
      {
        user_id: user.user_id,
        full_name: user.full_name,
        party_unit_name: user.party_unit.name,
        whatsapp_number: user.whatsapp_number,
        password: user.generated_password,
        role: user.role
      }
    end
  end

  private

  def valid?
    # Verify creator has party_unit
    unless creator.party_unit.present?
      @errors << 'You must be assigned to a party unit to perform setup'
      return false
    end

    # DPC cannot perform setup (lowest level, no children)
    if creator.party_unit.unit_type_dpc?
      @errors << 'DPC units cannot perform user setup (no child units)'
      return false
    end

    # Check if setup requires confirmation (already completed before)
    if creator.party_unit.setup_requires_confirmation? && !verify_password_confirmation
      @errors << 'Password confirmation is required for re-setup'
      return false
    end

    # Validate child_users_data
    if child_users_data.blank?
      @errors << 'At least one user must be specified'
      return false
    end

    # Validate all party_units are direct children
    child_party_unit_ids = child_users_data.map { |data| data[:party_unit_id] }
    direct_child_ids = creator.party_unit.children.pluck(:id)

    unless (child_party_unit_ids - direct_child_ids).empty?
      @errors << 'All party units must be direct children of your unit'
      return false
    end

    true
  end

  def verify_password_confirmation
    return false if @confirmation_password.blank?

    creator.valid_password?(@confirmation_password)
  end

  def create_users
    child_users_data.each do |user_data|
      party_unit = PartyUnit.find(user_data[:party_unit_id])

      # Use UserCreationService for each user
      service = UserCreationService.new(
        creator: creator,
        target_party_unit: party_unit,
        user_attributes: {
          full_name: user_data[:full_name],
          whatsapp_number: user_data[:whatsapp_number],
          role: user_data[:role] || :admin # Default to admin role
        }
      )

      if service.call
        @created_users << service.user
      else
        # Collect errors but continue if some users fail
        @errors += service.errors.map { |e| "#{party_unit.name}: #{e}" }
        raise ActiveRecord::Rollback if service.errors.any?
      end
    end

    # Update last_setup_attempt_at for tracking
    creator.party_unit.update!(last_setup_attempt_at: Time.current)
  end

  def mark_setup_complete
    # Mark setup as completed for this party unit
    creator.party_unit.update!(
      setup_completed_at: Time.current,
      setup_completed_by: creator
    )

    # Log bulk setup
    AuditLog.log_action(
      user: creator,
      action: 'bulk_user_setup',
      resource_type: 'PartyUnit',
      resource_id: creator.party_unit.id,
      change_data: {
        created_count: @created_users.count,
        is_retry: creator.party_unit.setup_requires_confirmation?,
        child_units: @created_users.map { |u| u.party_unit.name }
      }
    )
  end
end
