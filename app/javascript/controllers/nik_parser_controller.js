import { Controller } from "@hotwired/stimulus"

// Parses Indonesian NIK to extract gender and validates committee quota and constraints
export default class extends Controller {
    static targets = ["row", "saveButton", "statusLabel"]
    static values = {
        requiredWomen: { type: Number, default: 1 },
        requiredTotal: { type: Number, default: 3 }
    }

    connect() {
        console.log("Committee Form connected - Required Women:", this.requiredWomenValue, "Required Total:", this.requiredTotalValue)
        this.validateAll()
    }

    parseNik(event) {
        // Just trigger validation for all rows since duplicates affect everyone
        this.validateAll()
    }

    validateAll() {
        const rows = this.rowTargets
        let femaleCount = 0
        let filledCount = 0
        const seenNiks = new Map() // Check for duplicates within form

        // First pass: Clear status and gather valid NIKs
        rows.forEach((row, index) => {
            const nikInput = row.querySelector("input[name*='nik']")
            const statusEl = row.querySelector("[data-status]")
            const nik = nikInput?.value?.replace(/\s/g, '') || ''

            // Reset status first
            if (nik.length === 0) {
                statusEl.textContent = "..."
                statusEl.className = "text-gray-500 font-bold"
                return
            }

            // Check Length & Numeric
            if (nik.length !== 16 || !/^\d+$/.test(nik)) {
                statusEl.textContent = "❌ Format"
                statusEl.className = "text-red-500 font-bold text-xs"
                return
            }

            // Check for Duplicates in Form
            if (seenNiks.has(nik)) {
                statusEl.textContent = "❌ Duplikat"
                statusEl.className = "text-red-500 font-bold text-xs"
                // Also mark the original as duplicate
                const originalRow = rows[seenNiks.get(nik)]
                const originalStatus = originalRow.querySelector("[data-status]")
                originalStatus.textContent = "❌ Duplikat"
                originalStatus.className = "text-red-500 font-bold text-xs"
                return
            }
            seenNiks.set(nik, index)

            // Parse Date & Gender
            try {
                const dayRaw = parseInt(nik.substring(6, 8))
                const monthRaw = parseInt(nik.substring(8, 10))
                const yearRaw = parseInt(nik.substring(10, 12))

                let day = dayRaw
                let gender = "L"
                let genderClass = "text-blue-600"

                // Handle Female logic (> 40)
                if (dayRaw > 40) {
                    day = dayRaw - 40
                    gender = "P"
                    genderClass = "text-pink-600"
                }

                // Validate Day & Month Range
                if (day < 1 || day > 31 || monthRaw < 1 || monthRaw > 12) {
                    throw new Error("Invalid date")
                }

                // Validate Age (Min 18)
                // Guess year: if yearRaw > currentYearSuffix (e.g. 24) -> 19xx, else 20xx
                // This logic is imperfect but standard for NIK. 
                // Better: assume max age 100.
                const currentYear = new Date().getFullYear()
                const currentYearSuffix = currentYear % 100

                let fullYear = 0
                if (yearRaw > currentYearSuffix + 1) { // buffer? commonly use current year
                    fullYear = 1900 + yearRaw
                } else {
                    fullYear = 2000 + yearRaw
                }

                const birthDate = new Date(fullYear, monthRaw - 1, day)
                const ageDifMs = Date.now() - birthDate.getTime()
                const ageDate = new Date(ageDifMs)
                const age = Math.abs(ageDate.getUTCFullYear() - 1970)

                if (age < 21) {
                    statusEl.textContent = "❌ < 21th"
                    statusEl.className = "text-red-500 font-bold text-xs"
                    return
                }

                // Valid Entry
                statusEl.textContent = gender
                statusEl.className = genderClass + " font-bold text-lg"

                if (row.querySelector("input[name*='full_name']").value.trim().length > 0) {
                    filledCount++
                    if (gender === "P") femaleCount++
                }

            } catch (e) {
                statusEl.textContent = "❌ Tgl Lahir"
                statusEl.className = "text-red-500 font-bold text-xs"
            }
        })

        const reqWomen = this.requiredWomenValue
        const reqTotal = this.requiredTotalValue

        // Update status label
        if (this.hasStatusLabelTarget) {
            const totalMet = filledCount >= reqTotal
            const womenMet = femaleCount >= reqWomen

            this.statusLabelTarget.innerHTML = `
        <span class="${totalMet ? 'text-green-600' : 'text-gray-600'}">
          Terisi: ${filledCount}/${reqTotal} ${totalMet ? '✓' : ''}
        </span>
        <span class="mx-2">|</span>
        <span class="${womenMet ? 'text-green-600' : 'text-red-500'}">
          Perempuan: ${femaleCount}/${reqWomen} ${womenMet ? '✓' : '(kurang ' + (reqWomen - femaleCount) + ')'}
        </span>
      `
        }

        // Enable/disable save button
        if (this.hasSaveButtonTarget) {
            const canSave = filledCount >= reqTotal && femaleCount >= reqWomen
            this.saveButtonTarget.disabled = !canSave
            this.saveButtonTarget.className = canSave
                ? "w-full sm:w-auto sm:ml-auto py-3 px-6 bg-green-600 text-white font-bold rounded-lg shadow-md hover:bg-green-700 transition transform hover:scale-105"
                : "w-full sm:w-auto sm:ml-auto py-3 px-6 bg-gray-200 text-gray-500 font-bold rounded-lg cursor-not-allowed border border-gray-300"
        }
    }
}
