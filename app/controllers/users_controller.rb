# frozen_string_literal: true

# Controller for hierarchical user creation
# Allows users to create accounts for direct child party units only
# DPP creates DPW, DPW creates DPD, DPD creates DPC

class UsersController < ApplicationController
  before_action :authenticate_user!
  before_action :check_can_create_users, only: %i[new create]
  before_action :set_user, only: %i[show edit update destroy send_whatsapp]

  # GET /users
  def index
    @users = User.includes(:party_unit)
                 .where(party_unit_id: manageable_unit_ids)
                 .order(created_at: :desc)
                 .page(params[:page])
  end

  # GET /users/:id
  def show
    # User details with audit log
    @audit_logs = AuditLog.where(resource_type: 'User', resource_id: @user.id)
                          .order(created_at: :desc)
                          .limit(10)
  end

  # GET /users/new
  def new
    @user = User.new
    @manageable_units = current_user.party_unit.children.order(:name)
    @available_roles = available_roles_for_creation
  end

  # POST /users (supports both single and bulk creation)
  def create
    # Check if this is bulk creation (multiple users)
    if params[:users].present?
      create_bulk_users
    else
      create_single_user
    end
  end

  # GET /users/send_whatsapp_with_password
  def send_whatsapp_with_password
    # Direct send with password from URL params (for bulk creation)
    user_id = params[:user_id]
    password = params[:password]
    whatsapp = params[:whatsapp]
    unit_name = params[:unit]

    # Generate WhatsApp URL directly
    clean_number = whatsapp.gsub(/\D/, '')
    clean_number = "62#{clean_number[1..]}" if clean_number.start_with?('0')
    clean_number = "62#{clean_number}" unless clean_number.start_with?('62')

    login_url = new_user_session_url(host: request.host_with_port)

    message = <<~MESSAGE
      Selamat datang di Gerakan Rakyat!

      Akun Anda telah dibuat dengan informasi berikut:

      User ID: *#{user_id}*
      Password: *#{password}*
      Unit: #{unit_name}

      Link Login: #{login_url}

      PENTING:
      - Segera login dan ganti password Anda
      - Jangan bagikan kredensial ini kepada orang lain
      - Simpan informasi ini dengan aman

      Untuk bantuan, hubungi administrator Anda.

      Terima kasih!
    MESSAGE

    encoded_message = CGI.escape(message.strip)
    whatsapp_url = "https://wa.me/#{clean_number}?text=#{encoded_message}"

    redirect_to whatsapp_url, allow_other_host: true
  end

  # GET /users/:id/send_whatsapp
  def send_whatsapp
    password = nil

    # Check if this is from single user creation
    if session[:last_created_user] && session[:last_created_user][:user_id] == @user.id
      password = session[:last_created_user][:password]
      session.delete(:last_created_user) # Clear after use
    # Check if this is from bulk creation
    elsif session[:bulk_created_users] && session[:bulk_created_users][@user.id]
      password = session[:bulk_created_users][@user.id]
      # Don't delete yet, might need for other users
    end

    service = WhatsappMessageService.new(@user, password)
    whatsapp_url = service.call

    if whatsapp_url
      redirect_to whatsapp_url, allow_other_host: true
    else
      redirect_to user_path(@user), alert: service.errors.join(', ')
    end
  end

  # GET /users/:id/edit
  def edit
    # Only super_admin can edit any user
    return if current_user.super_admin?

    redirect_to users_path, alert: 'Hanya super admin yang dapat mengedit user.'
    nil
  end

  # PATCH /users/:id
  def update
    unless current_user.super_admin?
      redirect_to users_path, alert: 'Hanya super admin yang dapat mengedit user.'
      return
    end

    if @user.update(edit_user_params)
      redirect_to user_path(@user), notice: 'User berhasil diupdate.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /users/:id
  def destroy
    unless current_user.super_admin?
      redirect_to users_path, alert: 'Hanya super admin yang dapat menghapus user.'
      return
    end

    @user.destroy
    redirect_to users_path, notice: 'User berhasil dihapus.'
  end

  private

  def create_single_user
    target_party_unit = PartyUnit.find(params[:user][:party_unit_id])

    service = UserCreationService.new(
      creator: current_user,
      target_party_unit: target_party_unit,
      user_attributes: user_params.except(:party_unit_id)
    )

    if service.call
      @user = service.user
      @generated_password = service.generated_password

      # Store credentials in session (not flash) for WhatsApp link
      session[:last_created_user] = {
        user_id: @user.id,
        password: @generated_password
      }

      # Log success with audit
      flash[:notice] = "User #{@user.user_id} berhasil dibuat!"

      # Store credentials in flash for display on next page
      flash[:user_credentials] = {
        user_id: @user.user_id,
        password: @generated_password,
        whatsapp_number: @user.whatsapp_number
      }

      redirect_to user_path(@user)
    else
      @user = User.new(user_params)
      @manageable_units = current_user.party_unit.children.order(:name)
      @available_roles = available_roles_for_creation
      flash.now[:alert] = service.errors.join(', ')
      render :new, status: :unprocessable_entity
    end
  end

  def create_bulk_users
    created_users = []
    errors = []

    params[:users].each do |_index, user_data|
      next if user_data[:full_name].blank?

      target_party_unit = PartyUnit.find(user_data[:party_unit_id])

      service = UserCreationService.new(
        creator: current_user,
        target_party_unit: target_party_unit,
        user_attributes: user_data.except(:party_unit_id)
      )

      if service.call
        created_users << {
          user: service.user,
          password: service.generated_password
        }
      else
        errors << "#{target_party_unit.name}: #{service.errors.join(', ')}"
      end
    end

    if errors.empty?
      # Store all passwords in session for WhatsApp links
      session[:bulk_created_users] = {}
      created_users.each do |data|
        session[:bulk_created_users][data[:user].id] = data[:password]
      end

      flash[:notice] = "Berhasil membuat #{created_users.count} user!"
      flash[:bulk_created_users] = created_users.map do |data|
        {
          user_id: data[:user].user_id,
          full_name: data[:user].full_name,
          party_unit_name: data[:user].party_unit.name,
          whatsapp_number: data[:user].whatsapp_number,
          password: data[:password],
          role: data[:user].role,
          id: data[:user].id
        }
      end
      redirect_to users_path
    else
      flash.now[:alert] = "Beberapa user gagal dibuat: #{errors.join('; ')}"
      @manageable_units = current_user.party_unit.children.order(:name)
      @available_roles = available_roles_for_creation
      render :new, status: :unprocessable_entity
    end
  end

  def set_user
    @user = User.find(params[:id])

    # Authorize: can view users in own unit or child units
    return if manageable_unit_ids.include?(@user.party_unit_id)

    redirect_to users_path, alert: 'Anda tidak memiliki akses ke user ini.'
  end

  def check_can_create_users
    # DPC cannot create users (lowest level)
    if current_user.party_unit&.unit_type_dpc?
      redirect_to users_path, alert: 'DPC (tingkat terendah) tidak dapat membuat user.'
    end

    # User must have party_unit
    return if current_user.party_unit.present?

    redirect_to users_path, alert: 'Anda harus ditugaskan ke unit partai untuk membuat user.'
  end

  def manageable_unit_ids
    @manageable_unit_ids ||= begin
      ids = [current_user.party_unit_id]
      ids += current_user.party_unit.children.pluck(:id) if current_user.party_unit
      ids.compact
    end
  end

  def available_roles_for_creation
    # Super admin can create all roles
    return User.roles.keys if current_user.super_admin?

    # Role availability based on party unit level
    case current_user.party_unit&.unit_type&.to_sym
    when :dpp
      # DPP can create: admin, pengurus_inti, pengurus, staff
      # (super_admin and ketua_umum restricted to super_admin only)
      %w[admin pengurus_inti pengurus staff]
    when :dpw
      # DPW can create: admin, pengurus_inti, pengurus, staff
      %w[admin pengurus_inti pengurus staff]
    when :dpd
      # DPD can create: admin, pengurus_inti, pengurus, staff
      %w[admin pengurus_inti pengurus staff]
    when :dpc
      # DPC can ONLY create: pengurus
      %w[pengurus]
    else
      # Default for other cases
      %w[staff]
    end
  end

  def user_params
    params.require(:user).permit(
      :full_name,
      :whatsapp_number,
      :role,
      :party_unit_id
    )
  end

  def edit_user_params
    params.require(:user).permit(
      :full_name,
      :whatsapp_number,
      :role,
      :party_unit_id
    )
  end
end
