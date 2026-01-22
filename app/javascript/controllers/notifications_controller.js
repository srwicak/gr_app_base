import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

// Stimulus controller for real-time notifications
export default class extends Controller {
    static targets = ["dropdown", "badge"]

    connect() {
        // Initialize ActionCable subscription
        this.setupCableSubscription()

        // Close dropdown when clicking outside
        this.outsideClickHandler = this.handleOutsideClick.bind(this)
        document.addEventListener("click", this.outsideClickHandler)
    }

    disconnect() {
        document.removeEventListener("click", this.outsideClickHandler)

        if (this.subscription) {
            this.subscription.unsubscribe()
        }
    }

    toggle(event) {
        event.stopPropagation()

        if (this.hasDropdownTarget) {
            this.dropdownTarget.classList.toggle("hidden")
        }
    }

    handleOutsideClick(event) {
        if (!this.element.contains(event.target)) {
            this.close()
        }
    }

    close() {
        if (this.hasDropdownTarget) {
            this.dropdownTarget.classList.add("hidden")
        }
    }

    setupCableSubscription() {
        const consumer = createConsumer()

        this.subscription = consumer.subscriptions.create("NotificationsChannel", {
            connected: () => {
                console.log("Connected to NotificationsChannel")
            },

            disconnected: () => {
                console.log("Disconnected from NotificationsChannel")
            },

            received: (data) => {
                this.handleNotification(data)
            }
        })
    }

    handleNotification(data) {
        switch (data.type) {
            case "new_notification":
                this.updateBadge(data.count)
                this.showToast(data.title || "Notifikasi baru")
                break

            case "count_updated":
                this.updateBadge(data.count)
                break
        }
    }

    updateBadge(count) {
        if (this.hasBadgeTarget) {
            if (count > 0) {
                this.badgeTarget.textContent = count > 9 ? "9+" : count
                this.badgeTarget.classList.remove("hidden")
            } else {
                this.badgeTarget.classList.add("hidden")
            }
        } else if (count > 0) {
            // Create badge if it doesn't exist
            this.createBadge(count)
        }
    }

    createBadge(count) {
        const button = this.element.querySelector("button")
        if (!button) return

        const badge = document.createElement("span")
        badge.className = "absolute top-0 right-0 inline-flex items-center justify-center px-1.5 py-0.5 text-xs font-bold leading-none text-white transform translate-x-1/2 -translate-y-1/2 bg-red-600 rounded-full"
        badge.setAttribute("data-notifications-target", "badge")
        badge.textContent = count > 9 ? "9+" : count

        button.appendChild(badge)
    }

    showToast(message) {
        // Create toast notification
        const toast = document.createElement("div")
        toast.className = "fixed bottom-4 right-4 bg-orange-600 text-white px-4 py-3 rounded-lg shadow-lg z-50 animate-slide-in"
        toast.innerHTML = `
      <div class="flex items-center gap-3">
        <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"/>
        </svg>
        <span>${message}</span>
      </div>
    `

        document.body.appendChild(toast)

        // Remove toast after 5 seconds
        setTimeout(() => {
            toast.classList.add("animate-slide-out")
            setTimeout(() => toast.remove(), 300)
        }, 5000)
    }

    // Action to mark notification as read
    markAsRead(event) {
        const notificationId = event.currentTarget.dataset.notificationId

        if (this.subscription) {
            this.subscription.perform("mark_as_read", { notification_id: notificationId })
        }
    }

    // Action to mark all as read
    markAllAsRead() {
        if (this.subscription) {
            this.subscription.perform("mark_all_as_read")
        }
    }
}
