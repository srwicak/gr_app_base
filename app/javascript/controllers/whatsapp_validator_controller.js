import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["message", "link"]
    static values = {
        phone: String
    }

    connect() {
        this.updateLink()
    }

    updateLink() {
        const message = encodeURIComponent(this.messageTarget.value)
        const phone = this.phoneValue.replace(/\D/g, '') // Remove non-digits

        // Ensure phone starts with 62 if it starts with 0
        let cleanPhone = phone
        if (cleanPhone.startsWith('0')) {
            cleanPhone = '62' + cleanPhone.substring(1)
        } else if (!cleanPhone.startsWith('62')) {
            // Default to 62 if no country code
            cleanPhone = '62' + cleanPhone
        }

        this.linkTarget.href = `https://wa.me/${cleanPhone}?text=${message}`
    }
}
