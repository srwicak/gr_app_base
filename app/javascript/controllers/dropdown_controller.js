import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["menu"]

    connect() {
        this.element.addEventListener('click', (e) => {
            e.stopPropagation()
        })

        // Close menu when clicking outside
        document.addEventListener('click', this.clickOutside.bind(this))
    }

    disconnect() {
        document.removeEventListener('click', this.clickOutside.bind(this))
    }

    toggle() {
        this.menuTarget.classList.toggle("hidden")
    }

    clickOutside(event) {
        if (!this.element.contains(event.target)) {
            this.menuTarget.classList.add("hidden")
        }
    }
}
