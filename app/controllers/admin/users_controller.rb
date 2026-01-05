# frozen_string_literal: true

module Admin
  class UsersController < ApplicationController
    before_action :set_user, only: %i[show edit update destroy unlock]
    before_action :authorize_user, except: %i[index new create]

    # GET /admin/users
    def index
      @users = policy_scope([:admin, User]).includes(:party_unit).order(created_at: :desc).page(params[:page])
    end

    # GET /admin/users/:id
    def show
    end

    # GET /admin/users/new
    def new
      @user = User.new
      authorize [:admin, @user]

      # Get manageable party units (only direct children)
      @manageable_units = policy([:admin, @user]).manageable_party_units

      return unless @manageable_units.empty?

      redirect_to admin_users_path,
                  alert: 'Anda tidak memiliki unit yang dapat dikelola. Hanya dapat membuat user untuk unit anak langsung.'
    end

    # POST /admin/users
    def create
      @user = User.new(user_params)
      authorize [:admin, @user]

      # Double-check authorization for the target party_unit
      unless policy([:admin, @user]).can_create_for_unit?(@user.party_unit_id)
        redirect_to new_admin_user_path, alert: 'Anda hanya dapat membuat user untuk unit anak langsung.' and return
      end

      if @user.save
        # Log user creation
        AuditLog.log_action(
          user: current_user,
          action: 'create_user',
          resource_type: 'User',
          resource_id: @user.id,
          change_data: { email: @user.email, party_unit: @user.party_unit&.name }
        )

        redirect_to admin_users_path, notice: 'User berhasil dibuat.'
      else
        @manageable_units = policy([:admin, @user]).manageable_party_units
        render :new, status: :unprocessable_entity
      end
    end

    # GET /admin/users/:id/edit
    def edit
      @manageable_units = policy([:admin, @user]).manageable_party_units
    end

    # PATCH/PUT /admin/users/:id
    def update
      if @user.update(user_update_params)
        AuditLog.log_action(
          user: current_user,
          action: 'update_user',
          resource_type: 'User',
          resource_id: @user.id,
          change_data: @user.saved_changes
        )

        redirect_to admin_user_path(@user), notice: 'User berhasil diupdate.'
      else
        render :edit, status: :unprocessable_entity
      end
    end

    # DELETE /admin/users/:id
    def destroy
      if @user.destroy
        AuditLog.log_action(
          user: current_user,
          action: 'destroy_user',
          resource_type: 'User',
          resource_id: @user.id,
          change_data: { email: @user.email }
        )

        redirect_to admin_users_path, notice: 'User berhasil dihapus.'
      else
        redirect_to admin_users_path, alert: 'Gagal menghapus user.'
      end
    end

    # POST /admin/users/:id/unlock
    def unlock
      if @user.unlock_access!
        AuditLog.log_action(
          user: current_user,
          action: 'unlock_user',
          resource_type: 'User',
          resource_id: @user.id,
          change_data: { email: @user.email }
        )

        redirect_to admin_user_path(@user), notice: 'User berhasil di-unlock.'
      else
        redirect_to admin_user_path(@user), alert: 'Gagal unlock user.'
      end
    end

    private

    def set_user
      @user = User.find(params[:id])
    end

    def authorize_user
      authorize [:admin, @user]
    end

    def user_params
      params.require(:user).permit(
        :email,
        :full_name,
        :nik_encrypted,
        :phone_encrypted,
        :party_unit_id,
        :role,
        :password,
        :password_confirmation
      )
    end

    def user_update_params
      # Don't allow password updates via this controller
      params.require(:user).permit(
        :full_name,
        :phone_encrypted,
        :role
      )
    end
  end
end
