# frozen_string_literal: true

module PartyUnitsHelper
  # SK Status badge color helper
  def sk_status_badge_class(party_unit)
    case party_unit.sk_status.to_sym
    when :no_sk then 'secondary'
    when :sk_requested then 'warning'
    when :sk_blank_generated then 'info'
    when :sk_uploaded then 'primary'
    when :sk_approved then 'success'
    else 'secondary'
    end
  end

  # Check if user can manage a specific unit (for UI rendering)
  def can_manage_unit_ui?(unit)
    current_user&.can_manage_unit?(unit) || false
  end

  # Get manageable units for current user
  def manageable_units_for_current_user
    return PartyUnit.none unless current_user&.party_unit

    if current_user.party_unit.unit_type_dpp?
      # DPP can manage all units
      PartyUnit.all
    elsif current_user.party_unit.unit_type_dpw?
      # DPW can manage self + DPD + DPC descendants
      current_user.party_unit.subtree.where(unit_type: %i[dpw dpd dpc])
    elsif current_user.party_unit.unit_type_dpd?
      # DPD can manage self + DPC descendants
      current_user.party_unit.subtree.where(unit_type: %i[dpd dpc])
    else
      # DPC can only manage self
      PartyUnit.where(id: current_user.party_unit.id)
    end
  end
end
