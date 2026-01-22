import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="tabs"
export default class extends Controller {
    static targets = ["tab", "panel"]

    connect() {
        // Activate first tab on connect if none active
        this.showFirstTab()
    }

    showFirstTab() {
        if (this.tabTargets.length > 0) {
            const firstTabId = this.tabTargets[0].dataset.tabId
            this.activateTab(firstTabId)
        }
    }

    switch(event) {
        const tabId = event.currentTarget.dataset.tabId
        this.activateTab(tabId)
    }

    activateTab(tabId) {
        // Update tab styling
        this.tabTargets.forEach(tab => {
            if (tab.dataset.tabId === tabId) {
                tab.classList.remove("border-transparent", "text-gray-500", "hover:text-gray-700", "hover:border-gray-300")
                tab.classList.add("border-orange-500", "text-orange-600")
            } else {
                tab.classList.remove("border-orange-500", "text-orange-600")
                tab.classList.add("border-transparent", "text-gray-500", "hover:text-gray-700", "hover:border-gray-300")
            }
        })

        // Show/hide panels
        this.panelTargets.forEach(panel => {
            if (panel.dataset.tabId === tabId) {
                panel.classList.remove("hidden")
            } else {
                panel.classList.add("hidden")
            }
        })
    }
}
