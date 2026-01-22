# frozen_string_literal: true

class SkAdminsController < ApplicationController
  before_action :authenticate_user!
  before_action :ensure_authority!

  # GET /sk_admins
  # Todo List View
  def index
    # Scope requests based on user's authority
    @authority_unit = current_user.party_unit
    scope = SkRequest.for_authority(@authority_unit).includes(:party_unit, :requested_by)

    # Active tasks: Pending, Downloaded, Uploaded (Waiting Approval) / In Progress
    # Actually 'Uploaded' means waiting for approval if we had separate approval step.
    # Currently: Request -> Download -> Upload (Done/Approved).
    # Active: Pending (New), Downloaded (In Progress)
    # History: Uploaded/Approved

    @active_requests = scope.active.order(created_at: :desc)
    @history_requests = scope.history.order(updated_at: :desc).limit(50)
  end

  # GET /sk_admins/:id
  # Processing Page
  def show
    @sk_request = SkRequest.find(params[:id])
    @target_unit = @sk_request.party_unit

    # Ensure this request belongs to authority
    unless can_manage_request?(@sk_request)
      redirect_to sk_admins_path, alert: 'Anda tidak memiliki akses ke request ini.'
      return
    end

    @members = @target_unit.members.order(:position)
  end

  # GET /sk_admins/registry
  # List all SK with their numbers and links
  def registry
    @authority_unit = current_user.party_unit
    scope = SkRequest.for_authority(@authority_unit)
                     .includes(:party_unit, :requested_by)
                     .where.not(sk_number: nil)
                     .order(created_at: :desc)

    # Filter by year if provided
    if params[:year].present?
      @selected_year = params[:year].to_i
      scope = scope.where('EXTRACT(YEAR FROM sk_date) = ? OR EXTRACT(YEAR FROM created_at) = ?',
                          @selected_year, @selected_year)
    else
      @selected_year = nil
    end

    # Filter by status if provided
    scope = scope.where(status: params[:status]) if params[:status].present?

    @sk_requests = scope.page(params[:page]).per(25)

    # Available years for filter
    @available_years = SkRequest.for_authority(@authority_unit)
                                .where.not(sk_number: nil)
                                .pluck(Arel.sql('DISTINCT EXTRACT(YEAR FROM created_at)'))
                                .compact.sort.reverse
  end

  private

  def ensure_authority!
    return if current_user.can_manage_sk_requests?

    redirect_to dashboard_path, alert: 'Akses ditolak. Anda tidak memiliki wewenang manajemen SK.'
  end

  def can_manage_request?(sk_request)
    # Re-verify scope
    SkRequest.for_authority(current_user.party_unit).exists?(sk_request.id)
  end
end
