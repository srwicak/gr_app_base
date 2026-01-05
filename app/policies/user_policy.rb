# frozen_string_literal: true

# Pundit policy for User management with strict hierarchy enforcement
# RULE: A user can ONLY create accounts for party units that are DIRECT children of their own unit
#
# Examples:
#   - DPW Jabar can create user for DPD Bandung (direct child) ✅
#   - DPW Jabar CANNOT create user for DPD Surabaya (different province) ❌
#   - DPW Jabar CANNOT create user for DPP (parent) ❌
#   - DPW Jabar CANNOT create user for DPC Bogor (grandchild, not direct) ❌

class UserPolicy < ApplicationPolicy
  class Scope < Scope
    def resolve
      if user.admin?
        scope.all
      else
        # User can only see users in their own unit and direct children
        scope.where(party_unit_id: [user.party_unit_id] + user.party_unit.children.pluck(:id))
      end
    end
  end

  def index?
    user.present?
  end

  def show?
    user.admin? || same_unit? || direct_child_unit?
  end

  def create?
    # Can only create users for DIRECT children of their unit
    user.present? && can_manage_target_unit?
  end

  def new?
    create?
  end

  def update?
    user.admin? || same_unit?
  end

  def edit?
    update?
  end

  def destroy?
    user.admin? || (same_unit? && !record.admin?)
  end

  # Custom method to check if user can create an account for a specific party_unit
  def can_create_for_unit?(target_unit_id)
    return false unless user.party_unit.present?

    # Get target unit
    target_unit = PartyUnit.find_by(id: target_unit_id)
    return false unless target_unit

    # Check if target unit is a DIRECT child of user's unit
    user.party_unit.children.exists?(id: target_unit.id)
  end

  # Get list of party units that current user can create accounts for
  def manageable_party_units
    return PartyUnit.none unless user.party_unit.present?

    # Only direct children
    user.party_unit.children
  end

  private

  def same_unit?
    record.party_unit_id == user.party_unit_id
  end

  def direct_child_unit?
    return false unless user.party_unit.present?

    user.party_unit.children.exists?(id: record.party_unit_id)
  end

  def can_manage_target_unit?
    # For new records, check if the target party_unit_id is manageable
    return false unless user.party_unit.present?

    if record.new_record? && record.party_unit_id.present?
      can_create_for_unit?(record.party_unit_id)
    else
      true # For existing records, other methods handle authorization
    end
  end
end
