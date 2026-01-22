# frozen_string_literal: true

# Controller for managing user notifications
class NotificationsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_notification, only: %i[mark_as_read dismiss]
  helper_method :time_ago_in_words

  # GET /notifications
  def index
    @notifications = current_user.notifications
                                 .not_dismissed
                                 .recent
                                 .limit(50)

    respond_to do |format|
      format.html
      format.json { render json: notifications_json }
    end
  end

  # GET /notifications/unread_count
  def unread_count
    count = current_user.notifications.unread.count

    render json: { count: count }
  end

  # POST /notifications/:id/mark_as_read
  def mark_as_read
    @notification.mark_as_read!

    respond_to do |format|
      format.html { redirect_back(fallback_location: notifications_path) }
      format.json { render json: { success: true } }
    end
  end

  # POST /notifications/mark_all_as_read
  def mark_all_as_read
    current_user.notifications.unread.update_all(read_at: Time.current)

    respond_to do |format|
      format.html { redirect_back(fallback_location: notifications_path, notice: 'Semua notifikasi telah dibaca') }
      format.json { render json: { success: true } }
    end
  end

  # DELETE /notifications/:id/dismiss
  def dismiss
    @notification.dismiss!

    respond_to do |format|
      format.html { redirect_back(fallback_location: notifications_path) }
      format.json { render json: { success: true } }
    end
  end

  private

  def set_notification
    @notification = current_user.notifications.find(params[:id])
  end

  def notifications_json
    {
      notifications: @notifications.map do |n|
        {
          id: n.id,
          type: n.notification_type,
          title: n.title,
          message: n.message,
          action_url: n.action_url,
          read: n.read?,
          created_at: n.created_at.iso8601,
          time_ago: time_ago_in_words(n.created_at)
        }
      end,
      unread_count: current_user.notifications.unread.count
    }
  end

  def time_ago_in_words(time)
    # Helper to generate relative time strings
    diff = Time.current - time
    case diff
    when 0..59 then 'baru saja'
    when 60..3599 then "#{(diff / 60).to_i} menit yang lalu"
    when 3600..86_399 then "#{(diff / 3600).to_i} jam yang lalu"
    when 86_400..604_799 then "#{(diff / 86_400).to_i} hari yang lalu"
    else time.strftime('%d %B %Y')
    end
  end
end
