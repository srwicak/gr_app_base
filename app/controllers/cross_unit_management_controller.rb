# frozen_string_literal: true

# Controller for cross-unit management
# Allows DPP to manage all units, DPW to manage DPD/DPC within their region
class CrossUnitManagementController < ApplicationController
  before_action :authenticate_user!
  before_action :ensure_can_manage_cross_unit

  # GET /cross_unit_management
  def index
    @manageable_units = get_manageable_units
    @selected_unit = params[:unit_id].present? ? PartyUnit.find(params[:unit_id]) : nil
  end

  # GET /cross_unit_management/units_by_parent
  # AJAX endpoint for cascading dropdown
  def units_by_parent
    parent_id = params[:parent_id]
    unit_type = params[:unit_type]

    units = if parent_id.present?
              PartyUnit.where(parent_id: parent_id)
            elsif unit_type.present?
              get_units_by_type(unit_type)
            else
              []
            end

    # Filter by authorization
    units = units.select { |unit| current_user.can_manage_unit?(unit) }

    render json: units.map { |u| { id: u.id, name: u.name, unit_type: u.unit_type } }
  end

  # GET /cross_unit_management/unit_details
  # AJAX endpoint for getting unit status details
  def unit_details
    unit = PartyUnit.find(params[:id])

    # Check authorization
    unless current_user.can_manage_unit?(unit)
      render json: { error: 'Unauthorized' }, status: :forbidden
      return
    end

    render json: {
      id: unit.id,
      name: unit.name,
      unit_type: unit.unit_type,
      region_name: unit.region&.name,
      members_count: unit.members.count,
      women_count: unit.members.where(gender: :female).count,
      documents_count: unit.documents.count,
      documents_approved: unit.documents.approved.count,
      sk_status: unit.sk_status,
      readiness: unit.statistic&.readiness_percentage&.round(1) || 0,
      kepengurusan_complete: unit.kepengurusan_complete?,
      filled_by: unit.kepengurusan_filled_by&.name
    }
  end

  private

  def ensure_can_manage_cross_unit
    # Only DPP and DPW users can access cross-unit management
    return if current_user.party_unit&.unit_type_dpp? || current_user.party_unit&.unit_type_dpw?

    redirect_to dashboard_path, alert: 'Anda tidak memiliki akses ke fitur ini.'
  end

  def get_manageable_units
    return PartyUnit.none unless current_user.party_unit

    if current_user.party_unit.unit_type_dpp?
      # DPP can see all units
      PartyUnit.all.order(:unit_type, :name)
    elsif current_user.party_unit.unit_type_dpw?
      # DPW can see own unit + descendants (DPD, DPC within region)
      current_user.party_unit.subtree.order(:unit_type, :name)
    else
      PartyUnit.none
    end
  end

  def get_units_by_type(unit_type)
    units = PartyUnit.where(unit_type: unit_type)

    # For DPW users, filter by their region
    units = units.where(id: current_user.party_unit.subtree.pluck(:id)) if current_user.party_unit&.unit_type_dpw?

    units.order(:name)
  end
end
