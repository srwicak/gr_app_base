# frozen_string_literal: true

# Controller for bulk user setup functionality
# Allows creating users for all direct child party units at once
# Implements one-time setup with password confirmation for retries

class UserSetupsController < ApplicationController
  before_action :authenticate_user!
  before_action :check_can_setup, only: %i[new create verify_password]

  # GET /user_setup/new
  def new
    @party_unit = current_user.party_unit
    @child_units = @party_unit.children.order(:name)

    # Check if setup already completed
    if @party_unit.setup_completed?
      @requires_confirmation = true
      @last_setup_info = {
        completed_at: @party_unit.setup_completed_at,
        completed_by: @party_unit.setup_completed_by&.full_name,
        last_attempt: @party_unit.last_setup_attempt_at
      }
    end

    # Prepare form data for each child unit
    @child_users_form = @child_units.map do |unit|
      {
        party_unit: unit,
        full_name: '',
        whatsapp_number: '',
        role: 'admin' # Default role
      }
    end
  end

  # POST /user_setup/verify_password
  def verify_password
    if current_user.valid_password?(params[:confirmation_password])
      # Password verified, proceed to setup
      session[:setup_password_verified] = true
      session[:setup_password_verified_at] = Time.current.to_i
      redirect_to new_user_setup_path, notice: 'Password verified. You can now proceed with setup.'
    else
      redirect_to new_user_setup_path, alert: 'Password salah. Silakan coba lagi.'
    end
  end

  # POST /user_setup
  def create
    # Check if password verification is needed and valid
    if current_user.party_unit.setup_requires_confirmation? && !password_verification_valid?
      redirect_to new_user_setup_path, alert: 'Verification required. Please verify your password first.'
      return
    end

    # Prepare user data from params
    child_users_data = prepare_child_users_data

    if child_users_data.empty?
      redirect_to new_user_setup_path, alert: 'Tidak ada data user yang diisi.'
      return
    end

    # Execute bulk setup
    service = BulkUserSetupService.new(
      creator: current_user,
      child_users_data: child_users_data,
      confirmation_password: session[:setup_password_verified] ? 'verified' : nil
    )

    if service.call
      @created_users = service.created_users
      @summary = service.summary

      # Clear password verification
      clear_password_verification

      flash[:notice] = "Setup berhasil! #{@created_users.count} user telah dibuat."
      render :summary
    else
      @party_unit = current_user.party_unit
      @child_units = @party_unit.children.order(:name)
      flash.now[:alert] = "Setup gagal: #{service.errors.join(', ')}"
      render :new, status: :unprocessable_entity
    end
  end

  private

  def check_can_setup
    # DPC cannot perform setup (no children)
    if current_user.party_unit&.unit_type_dpc?
      redirect_to dashboard_path, alert: 'DPC (tingkat terendah) tidak dapat melakukan setup user.'
    end

    # User must have party_unit
    unless current_user.party_unit.present?
      redirect_to dashboard_path, alert: 'Anda harus ditugaskan ke unit partai untuk melakukan setup.'
    end

    # Must have child units
    return unless current_user.party_unit.children.empty?

    redirect_to dashboard_path, alert: 'Tidak ada unit anak untuk di-setup.'
  end

  def prepare_child_users_data
    return [] unless params[:child_users].present?

    params[:child_users].permit!.to_h.map do |_index, user_data|
      next if user_data[:full_name].blank? || user_data[:whatsapp_number].blank?

      {
        party_unit_id: user_data[:party_unit_id].to_i,
        full_name: user_data[:full_name],
        whatsapp_number: user_data[:whatsapp_number],
        role: user_data[:role] || 'admin'
      }
    end.compact
  end

  def password_verification_valid?
    return false unless session[:setup_password_verified]

    # Check if verification is still valid (within 10 minutes)
    verified_at = session[:setup_password_verified_at].to_i
    Time.current.to_i - verified_at < 600 # 10 minutes
  end

  def clear_password_verification
    session.delete(:setup_password_verified)
    session.delete(:setup_password_verified_at)
  end
end
