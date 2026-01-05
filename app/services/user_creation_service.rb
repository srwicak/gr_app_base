# frozen_string_literal: true

# Service for creating individual users for direct child party units
# Enforces hierarchical creation: DPP→DPW, DPW→DPD, DPD→DPC
# Only super_admin can create other super_admin users

class UserCreationService
  attr_reader :creator, :target_party_unit, :user_attributes, :user, :errors

  def initialize(creator:, target_party_unit:, user_attributes:)
    @creator = creator
    @target_party_unit = target_party_unit
    @user_attributes = user_attributes
    @errors = []
    @user = nil
  end

  # Class method for convenience
  def self.call(creator:, target_party_unit:, user_attributes:)
    new(creator: creator, target_party_unit: target_party_unit, user_attributes: user_attributes).call
  end

  def call
    return false unless valid?

    create_user
  end

  # Get the generated password (only available after successful creation)
  def generated_password
    @user&.generated_password
  end

  private

  def valid?
    # Validate creator has permission
    unless can_create_user?
      @errors << 'You do not have permission to create users for this unit'
      return false
    end

    # Validate target party unit is direct child
    unless is_direct_child?
      @errors << 'You can only create users for direct child units'
      return false
    end

    # Validate super_admin creation restriction
    if user_attributes[:role]&.to_sym == :super_admin && !creator.super_admin?
      @errors << 'Only super_admin can create other super_admin users'
      return false
    end

    # Validate hierarchy: DPC is lowest level, cannot create users
    if creator.party_unit&.unit_type_dpc?
      @errors << 'DPC (lowest level) cannot create users'
      return false
    end

    true
  end

  def can_create_user?
    # Super admin can create users for any unit
    return true if creator.super_admin?

    # Regular users can only create for their own direct children
    creator.party_unit.present?
  end

  def is_direct_child?
    # Super admin can create for any unit
    return true if creator.super_admin?

    # Check if target is a direct child of creator's unit
    creator.party_unit.children.exists?(id: target_party_unit.id)
  end

  def create_user
    # Generate username
    username = UsernameGeneratorService.call(target_party_unit)
    return false unless username

    # Generate password FIRST before creating user
    generated_pwd = Devise.friendly_token.first(8)

    # Create user object first without password to avoid mass assignment issues with Devise
    @user = User.new(
      user_id: username,
      party_unit_id: target_party_unit.id,
      full_name: user_attributes[:full_name] || user_attributes['full_name'],
      whatsapp_number: user_attributes[:whatsapp_number] || user_attributes['whatsapp_number'],
      role: 'pengurus'
    )

    # Validate inputs presence manually if needed, but handled by model validation

    # Explicitly set password attributes to ensure Devise setters trigger correctly
    @user.password = generated_pwd
    @user.password_confirmation = generated_pwd
    @user.temp_password = generated_pwd

    if @user.save
      # Log creation
      AuditLog.log_action(
        user: creator,
        action: 'create_user_hierarchical',
        resource_type: 'User',
        resource_id: @user.id,
        change_data: {
          created_user_id: @user.user_id,
          party_unit: target_party_unit.name,
          role: @user.role
        }
      )

      true
    else
      @errors += @user.errors.full_messages
      false
    end
  end
end
