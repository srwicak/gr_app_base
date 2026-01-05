# frozen_string_literal: true

class PasswordsController < ApplicationController
  before_action :authenticate_user!

  # GET /profile/password/edit
  def edit
  end

  # PATCH /profile/password
  def update
    if current_user.change_password!(
      password_params[:current_password],
      password_params[:new_password]
    )
      bypass_sign_in(current_user) # Re-authenticate after password change
      redirect_to root_path, notice: 'Password berhasil diubah.'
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
