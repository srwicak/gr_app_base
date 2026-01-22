# frozen_string_literal: true

# Channel for real-time notifications
# Subscribes to user-specific notification stream

class NotificationsChannel < ApplicationCable::Channel
  def subscribed
    stream_from "notifications_#{current_user.id}"
  end

  def unsubscribed
    # Any cleanup needed when channel is unsubscribed
    stop_all_streams
  end

  # Mark notification as read
  def mark_as_read(data)
    notification = current_user.notifications.find_by(id: data['notification_id'])
    notification&.mark_as_read!
  end

  # Mark all notifications as read
  def mark_all_as_read
    current_user.notifications.unread.update_all(read_at: Time.current)
    broadcast_count
  end

  # Dismiss notification
  def dismiss(data)
    notification = current_user.notifications.find_by(id: data['notification_id'])
    notification&.dismiss!
    broadcast_count
  end

  private

  def broadcast_count
    ActionCable.server.broadcast(
      "notifications_#{current_user.id}",
      {
        type: 'count_updated',
        count: current_user.notifications.unread.count
      }
    )
  end
end
