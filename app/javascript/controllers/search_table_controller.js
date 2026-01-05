// Realtime search controller for filtering table rows
// Usage: data-controller="search-table" on parent container
//        data-search-table-target="input" on search input
//        data-search-table-target="row" on each searchable row
//        data-searchable="value1, value2" on each row for searchable content

import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["input", "row", "card", "count", "noResults"]

    connect() {
        this.updateCount()
    }

    search() {
        const query = this.inputTarget.value.toLowerCase().trim()
        let visibleCount = 0

        // Filter table rows (desktop)
        if (this.hasRowTarget) {
            this.rowTargets.forEach(row => {
                const searchable = row.dataset.searchable?.toLowerCase() || row.textContent.toLowerCase()
                const isVisible = query === "" || searchable.includes(query)

                row.style.display = isVisible ? "" : "none"
                if (isVisible) visibleCount++
            })
        }

        // Filter cards (mobile)
        if (this.hasCardTarget) {
            this.cardTargets.forEach(card => {
                const searchable = card.dataset.searchable?.toLowerCase() || card.textContent.toLowerCase()
                const isVisible = query === "" || searchable.includes(query)

                card.style.display = isVisible ? "" : "none"
                // Only count once (from rows or cards)
                if (!this.hasRowTarget && isVisible) visibleCount++
            })
        }

        // Update visible count
        this.updateCount(visibleCount)

        // Show/hide no results message
        this.toggleNoResults(visibleCount === 0 && query !== "")
    }

    updateCount(count = null) {
        if (this.hasCountTarget) {
            if (count === null) {
                count = this.hasRowTarget ? this.rowTargets.length : (this.hasCardTarget ? this.cardTargets.length : 0)
            }
            this.countTarget.textContent = count
        }
    }

    toggleNoResults(show) {
        if (this.hasNoResultsTarget) {
            this.noResultsTarget.style.display = show ? "" : "none"
        }
    }

    // Clear search and show all rows
    clear() {
        if (this.hasInputTarget) {
            this.inputTarget.value = ""
            this.search()
            this.inputTarget.focus()
        }
    }
}
