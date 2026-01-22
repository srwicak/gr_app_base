# frozen_string_literal: true

class DashboardController < ApplicationController
  before_action :authenticate_user!
  before_action :set_party_unit

  # GET /dashboard
  # Top-down view: DPP → DPW (provinces) → DPD (regencies) → DPC (districts)
  def index
    @hierarchy_stats = HierarchyStatisticsService.new(@party_unit).calculate_statistics

    # Override document counts with direct counts to avoid stale cache issues
    current_docs = @party_unit.documents.count
    @hierarchy_stats[:document_stats][:total] = current_docs
    @hierarchy_stats[:document_stats][:complete] =
      @hierarchy_stats[:document_stats][:approved] >= @hierarchy_stats[:document_stats][:required]
    @stats = calculate_dashboard_stats
    @child_units = fetch_child_units_with_stats

    respond_to do |format|
      format.html
      format.turbo_stream
    end
  end

  # GET /dashboard/unit/:id
  # Drill down ke child unit
  def show_unit
    @child_unit = PartyUnit.find(params[:id])

    # Security: only show units current user has access to
    unless current_user.can_manage_unit?(@child_unit)
      redirect_to dashboard_path, alert: 'Anda tidak memiliki akses ke unit ini'
      return
    end

    @hierarchy_stats = HierarchyStatisticsService.new(@child_unit).calculate_statistics

    # Override document counts with direct counts to avoid stale cache issues
    current_docs = @child_unit.documents.count
    @hierarchy_stats[:document_stats][:total] = current_docs
    @hierarchy_stats[:document_stats][:complete] =
      @hierarchy_stats[:document_stats][:approved] >= @hierarchy_stats[:document_stats][:required]
    @child_units = fetch_child_units_with_stats_for(@child_unit)

    # Load documents for this unit (for per-unit document section)
    @documents = @child_unit.documents.includes(:uploaded_by, :validated_by).order(:document_type)
    @required_types = Document.required_types_for(@child_unit)
    @documents_by_type = @documents.group_by(&:document_type)

    # Check if current user can validate documents for this unit
    # User can validate if they are from a parent/ancestor unit
    @can_validate = current_user.party_unit&.descendants&.include?(@child_unit)

    respond_to do |format|
      format.html { render :show_unit }
      format.json { render json: @hierarchy_stats }
    end
  end

  # GET /dashboard/map_data.json
  def map_data
    # Cache key based on user's party unit and last update time
    cache_key = "map_data/#{@party_unit.id}/#{cache_version}"

    @map_data = Rails.cache.fetch(cache_key, expires_in: 5.minutes) do
      build_map_data
    end

    render json: @map_data
  end

  # GET /dashboard/statistics
  def statistics
    @stats = calculate_dashboard_stats
  end

  private

  def set_party_unit
    @party_unit = current_user.party_unit

    return if @party_unit

    redirect_to root_path, alert: 'You must be assigned to a party unit to access the dashboard'
  end

  def calculate_dashboard_stats
    stat = @party_unit.statistic || @party_unit.create_statistic!

    # Calculate aggregated stats from all descendants + self for display
    hierarchy_ancestry = [@party_unit.ancestry, @party_unit.id].compact.join('/')
    all_children_docs = Document.joins(:party_unit)
                                .where('party_units.ancestry LIKE ? OR party_units.id = ?',
                                       "#{hierarchy_ancestry}%", @party_unit.id)

    {
      total_members: stat.total_members,
      total_women: stat.total_women,
      total_documents: stat.total_documents,
      completed_documents: stat.completed_documents,
      readiness_percentage: stat.readiness_percentage,
      status_label: stat.status_label,
      status_color: stat.status_color,

      # Aggregated stats from children
      children_count: @party_unit.children.count,
      children_verified: @party_unit.children.where(status: :verified).count,
      children_pending: @party_unit.children.where(status: :submitted).count,

      # Additional stats for new dashboard cards
      total_structures: @party_unit.descendants.count + 1, # +1 for self
      total_sk_generated: stat.total_sk_generated || 0,
      total_documents_hierarchy: all_children_docs.count,
      total_validated: all_children_docs.where(is_manually_validated: true).count
    }
  end

  def fetch_child_units_with_stats
    fetch_child_units_with_stats_for(@party_unit)
  end

  def fetch_child_units_with_stats_for(unit)
    children = case unit.unit_type.to_sym
               when :dpp
                 # DPP sees all DPW (provinces)
                 unit.children.includes(:region, :statistic, :documents).order('regions.name')
               when :dpw
                 # DPW sees all DPD in their province
                 unit.children.includes(:region, :statistic, :documents).order('regions.name')
               when :dpd
                 # DPD sees all DPC in their regency
                 unit.children.includes(:region, :statistic, :documents).order('regions.name')
               when :dpc
                 # DPC has no children, show members instead
                 return unit.members.includes(:registered_by).order(created_at: :desc).limit(50)
               end

    # Enhance with hierarchy statistics from DB (Cached)
    children.map do |child|
      # Pre-load statistic to avoid N+1
      stat = child.statistic

      {
        unit: child,
        stats: {
          is_successful: stat&.is_successful || false,
          completion_percentage: calculate_completion_percentage(stat),
          total_children: stat&.total_children || 0,
          complete_children: stat&.complete_children || 0,
          member_stats: {
            total: stat&.total_members || 0,
            count_met: (stat&.total_members || 0) >= child.minimum_member_requirement,
            required_minimum: child.minimum_member_requirement
          },
          document_stats: {
            total: child.documents.size,
            approved: stat&.completed_documents || 0,
            required: required_documents_for(child),
            complete: (stat&.completed_documents || 0) >= required_documents_for(child)
          }
        }
      }
    end
  end

  def calculate_completion_percentage(stat)
    return 0.0 unless stat
    return stat.readiness_percentage if stat.total_children.zero?

    (stat.complete_children.to_f / stat.total_children * 100).round(1)
  end

  def required_documents_for(unit)
    Document.required_types_for(unit).count
  end

  def fetch_child_units
    case @party_unit.unit_type.to_sym
    when :dpp
      # DPP sees all DPW (38 provinces)
      @party_unit.children.includes(:region, :statistic).order('regions.name')
    when :dpw
      # DPW sees all DPD in their province
      @party_unit.children.includes(:region, :statistic).order('regions.name')
    when :dpd
      # DPD sees all DPC in their regency
      @party_unit.children.includes(:region, :statistic).order('regions.name')
    when :dpc
      # DPC has no children, show members instead
      @party_unit.members.includes(:registered_by).order(created_at: :desc).limit(50)
    end
  end

  def build_map_data
    # Build different map data based on unit type
    case @party_unit.unit_type.to_sym
    when :dpp
      build_province_map_data
    when :dpw
      build_regency_map_data
    when :dpd, :dpc
      # No map for DPD/DPC, just return empty
      []
    end
  end

  def build_province_map_data
    # Get all DPW (province level units)
    @party_unit.children.includes(:region, :statistic).map do |dpw|
      stat = dpw.statistic
      percentage = calculate_completion_percentage(stat)
      is_success = stat&.is_successful || false

      {
        id: dpw.id,
        name: dpw.name,
        code: dpw.region_code,
        latitude: dpw.region&.latitude,
        longitude: dpw.region&.longitude,
        readiness: percentage,
        color: readiness_color(percentage, is_success),
        status: dpw.status,
        members_count: stat&.total_members || 0,
        url: dashboard_unit_path(dpw)
      }
    end.compact
  end

  def build_regency_map_data
    # Get all DPD (regency level units) in this province
    @party_unit.children.includes(:region, :statistic).map do |dpd|
      stat = dpd.statistic
      percentage = calculate_completion_percentage(stat)
      is_success = stat&.is_successful || false

      {
        id: dpd.id,
        name: dpd.name,
        code: dpd.region_code,
        latitude: dpd.region&.latitude,
        longitude: dpd.region&.longitude,
        readiness: percentage,
        color: readiness_color(percentage, is_success),
        status: dpd.status,
        members_count: stat&.total_members || 0,
        url: dashboard_unit_path(dpd)
      }
    end.compact
  end

  def readiness_color(percentage, is_successful = false)
    if is_successful || percentage >= 100
      '#f97316' # Orange (Tailwind orange-500)
    elsif percentage <= 0
      '#ef4444' # Red (Tailwind red-500)
    elsif percentage <= 50
      '#facc15' # Yellow (Tailwind yellow-400)
    else
      '#22c55e' # Green (Tailwind green-500)
    end
  end

  def cache_version
    # Invalidate cache when any child unit's stats are updated
    @party_unit.children.maximum(:updated_at)&.to_i || Time.current.to_i
  end
end
