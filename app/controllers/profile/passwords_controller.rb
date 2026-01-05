# frozen_string_literal: true

module Profile
  class PasswordsController < ApplicationController
    before_action :authenticate_user!

    # GET /profile/password/edit
    def edit
    end

    # PATCH /profile/password
    def update
      # Validate password confirmation
      if password_params[:new_password] != password_params[:new_password_confirmation]
        flash.now[:alert] = 'Password baru dan konfirmasi tidak cocok.'
        render :edit, status: :unprocessable_entity
        return
      end

      # Validate password strength
      if password_params[:new_password].length < 8
        flash.now[:alert] = 'Password harus minimal 8 karakter.'
        render :edit, status: :unprocessable_entity
        return
      end

      if current_user.change_password!(
        password_params[:current_password],
        password_params[:new_password]
      )
        # Clear temp password if exists
        current_user.update_column(:temp_password, nil) if current_user.respond_to?(:temp_password)

        # Log successful password change
        AuditLog.log_action(
          user: current_user,
          action: 'password_change',
          resource_type: 'User',
          resource_id: current_user.id,
          change_data: { changed_at: Time.current }
        )

        bypass_sign_in(current_user) # Re-authenticate after password change
        redirect_to dashboard_path, notice: 'Password berhasil diubah. Simpan password baru Anda dengan aman.'
      else
        flash.now[:alert] = 'Password lama tidak sesuai.'
        render :edit, status: :unprocessable_entity
      end
    end

    private

    def password_params
      params.require(:user).permit(:current_password, :new_password, :new_password_confirmation)
    end
  end
end
