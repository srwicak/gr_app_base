class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Pundit authorization
  include Pundit::Authorization

  # Devise authentication
  before_action :authenticate_user!, unless: :devise_controller?

  # Pundit exception handling
  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  # Set timezone from user or default
  around_action :set_time_zone, if: :current_user

  private

  def set_time_zone(&block)
    Time.use_zone('Jakarta', &block)
  end

  def user_not_authorized
    flash[:alert] = 'Anda tidak memiliki akses untuk melakukan aksi ini.'
    redirect_to(request.referrer || root_path)
  end
end
