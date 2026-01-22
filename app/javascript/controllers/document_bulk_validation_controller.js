import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["checkbox", "bulkButton", "selectedCount"]

    connect() {
        this.updateUI()
    }

    toggle() {
        this.updateUI()
    }

    selectAll(event) {
        this.checkboxTargets.forEach(checkbox => {
            checkbox.checked = event.target.checked
        })
        this.updateUI()
    }

    updateUI() {
        const selectedCount = this.checkboxTargets.filter(checkbox => checkbox.checked).length

        if (this.hasSelectedCountTarget) {
            this.selectedCountTarget.textContent = selectedCount
        }

        if (this.hasBulkButtonTarget) {
            if (selectedCount > 0) {
                this.bulkButtonTarget.classList.remove("hidden")
            } else {
                this.bulkButtonTarget.classList.add("hidden")
            }
        }
    }
}
