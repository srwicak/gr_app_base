# frozen_string_literal: true

# Controller for internal user management (same level)
# Allows creating users within the same party unit
# E.g., DPP can create more DPP users, DPW can create more DPW users

module Internal
  class UsersController < ApplicationController
    before_action :authenticate_user!
    before_action :set_user, only: %i[show send_whatsapp]

    # GET /internal/users
    def index
      @users = User.includes(:party_unit)
                   .where(party_unit_id: current_user.party_unit_id)
                   .order(created_at: :desc)
                   .page(params[:page])
    end

    # GET /internal/users/:id
    def show
      @audit_logs = AuditLog.where(resource_type: 'User', resource_id: @user.id)
                            .order(created_at: :desc)
                            .limit(10)
    end

    # GET /internal/users/new
    def new
      @user = User.new
      @party_unit = current_user.party_unit
      @available_roles = available_roles_for_creation
    end

    # POST /internal/users
    def create
      # Create user for same party unit
      service = UserCreationService.new(
        creator: current_user,
        target_party_unit: current_user.party_unit,
        user_attributes: user_params.merge(party_unit_id: current_user.party_unit_id)
      )

      if service.call
        @user = service.user
        @generated_password = service.generated_password

        # Store credentials in session for WhatsApp link
        session[:last_created_user] = {
          user_id: @user.id,
          password: @generated_password
        }

        flash[:notice] = "User #{@user.user_id} berhasil dibuat untuk #{current_user.party_unit.name}!"

        flash[:user_credentials] = {
          user_id: @user.user_id,
          password: @generated_password,
          whatsapp_number: @user.whatsapp_number
        }

        redirect_to internal_user_path(@user)
      else
        @user = User.new(user_params)
        @party_unit = current_user.party_unit
        @available_roles = available_roles_for_creation
        flash.now[:alert] = service.errors.join(', ')
        render :new, status: :unprocessable_entity
      end
    end

    # GET /internal/users/:id/send_whatsapp
    def send_whatsapp
      if session[:last_created_user] && session[:last_created_user][:user_id] == @user.id
        password = session[:last_created_user][:password]
        session.delete(:last_created_user)
      else
        password = nil
      end

      service = WhatsappMessageService.new(@user, password)
      whatsapp_url = service.call

      if whatsapp_url
        redirect_to whatsapp_url, allow_other_host: true
      else
        redirect_to internal_user_path(@user), alert: service.errors.join(', ')
      end
    end

    private

    def set_user
      @user = User.find(params[:id])

      return if @user.party_unit_id == current_user.party_unit_id

      redirect_to internal_users_path, alert: 'Anda tidak memiliki akses ke user ini.'
    end

    def available_roles_for_creation
      if current_user.super_admin?
        User.roles.keys
      else
        # Role availability based on party unit level
        case current_user.party_unit&.unit_type&.to_sym
        when :dpp
          %w[admin pengurus_inti pengurus staff]
        when :dpw
          %w[admin pengurus_inti pengurus staff]
        when :dpd
          %w[admin pengurus_inti pengurus staff]
        when :dpc
          # DPC can ONLY have: pengurus
          %w[pengurus]
        else
          %w[staff]
        end
      end
    end

    def user_params
      params.require(:user).permit(
        :full_name,
        :whatsapp_number,
        :role
      )
    end
  end
end
