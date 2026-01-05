import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = [
        "tbody", "row", "rowTemplate", "addButton", "saveButton",
        "filledCount", "totalCount", "womenCount", "womenRequired", "womenStatus",
        "nameInput", "nikInput", "phoneInput", "genderStatus", "positionInput"
    ]

    static values = {
        max: Number
    }

    connect() {
        this.positionCounts = {
            "Wakil Ketua": 0,
            "Wakil Sekretaris": 0,
            "Wakil Bendahara": 0
        }
        this.nextIndex = 3 // Start after KSB
        this.validateAll()
    }

    addPosition(event) {
        event.preventDefault()

        const currentCount = this.rowTargets.length
        if (currentCount >= this.maxValue) {
            alert(`Maksimal ${this.maxValue} pengurus untuk unit ini`)
            return
        }

        // Ask which position to add
        const available = []
        if (this.positionCounts["Wakil Ketua"] < 2) available.push("Wakil Ketua")
        if (this.positionCounts["Wakil Sekretaris"] < 1) available.push("Wakil Sekretaris")
        if (this.positionCounts["Wakil Bendahara"] < 1) available.push("Wakil Bendahara")

        if (available.length === 0) {
            alert("Semua posisi tambahan sudah ditambahkan")
            return
        }

        const choice = prompt(`Pilih posisi:\n${available.map((p, i) => `${i + 1}. ${p}`).join('\n')}`)
        const choiceIdx = parseInt(choice) - 1

        if (choiceIdx < 0 || choiceIdx >= available.length) return

        const position = available[choiceIdx]
        this.addRow(position)
    }

    addRow(position) {
        const newRow = document.createElement('tr')
        newRow.dataset.dynamicMemberFormTarget = "row"
        newRow.dataset.position = position
        newRow.classList.add('hover:bg-gray-50')

        const idx = this.nextIndex++
        const wakilNumber = this.positionCounts[position] + 1
        const displayPosition = position === "Wakil Ketua" && wakilNumber > 1
            ? `${position} ${wakilNumber}`
            : position

        newRow.innerHTML = `
      <td class="px-4 py-3">
        <span class="font-medium text-gray-900 text-sm">${displayPosition}</span>
        <input type="hidden" name="members[${idx}][position]" value="${position}" data-dynamic-member-form-target="positionInput">
      </td>
      <td class="px-4 py-2">
        <input type="text" 
               name="members[${idx}][full_name]" 
               placeholder="Nama sesuai KTP"
               data-action="input->dynamic-member-form#validateAll"
               data-dynamic-member-form-target="nameInput"
               class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-orange-500 focus:border-orange-500 text-sm font-medium text-gray-900 placeholder-gray-400">
      </td>
      <td class="px-4 py-2">
        <input type="text" 
               name="members[${idx}][nik_encrypted]" 
               placeholder="16 digit NIK"
               maxlength="16"
               inputmode="numeric"
               pattern="[0-9]*"
               data-action="input->dynamic-member-form#parseNik"
               data-dynamic-member-form-target="nikInput"
               class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-orange-500 focus:border-orange-500 text-sm font-mono tracking-wider text-gray-900 placeholder-gray-400">
      </td>
      <td class="px-4 py-2 text-center">
        <span data-dynamic-member-form-target="genderStatus" class="text-gray-400 text-xs">...</span>
      </td>
      <td class="px-4 py-2">
        <input type="tel" 
               name="members[${idx}][phone_encrypted]" 
               placeholder="08xxxxxxxxxx"
               data-dynamic-member-form-target="phoneInput"
               class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-orange-500 focus:border-orange-500 text-sm font-medium text-gray-900 placeholder-gray-400">
      </td>
      <td class="px-4 py-2 text-center">
        <button type="button" 
                data-action="click->dynamic-member-form#removePosition"
                class="text-red-600 hover:text-red-800"
                title="Hapus">
          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"/>
          </svg>
        </button>
      </td>
    `

        this.tbodyTarget.appendChild(newRow)
        this.positionCounts[position]++
        this.validateAll()
    }

    removePosition(event) {
        event.preventDefault()
        const row = event.target.closest('tr')
        const position = row.dataset.position

        row.remove()
        if (this.positionCounts[position]) {
            this.positionCounts[position]--
        }

        this.validateAll()
    }

    parseNik(event) {
        const input = event.target
        const nik = input.value
        const row = input.closest('tr')
        const genderStatus = row.querySelector('[data-dynamic-member-form-target="genderStatus"]')

        if (nik.length === 16) {
            const dayCode = parseInt(nik.substring(6, 8))
            const isWoman = dayCode > 40
            const gender = isWoman ? 'Perempuan' : 'Laki-laki'

            genderStatus.textContent = isWoman ? 'P' : 'L'
            genderStatus.className = `inline-flex items-center px-2 py-0.5 rounded text-xs font-medium ${isWoman ? 'bg-pink-100 text-pink-800' : 'bg-blue-100 text-blue-800'}`
            genderStatus.dataset.gender = gender
        } else {
            genderStatus.textContent = '...'
            genderStatus.className = 'text-gray-400 text-xs'
            delete genderStatus.dataset.gender
        }

        this.validateAll()
    }

    validateAll() {
        let filledCount = 0
        let womenCount = 0
        let totalRows = 0

        this.rowTargets.forEach(row => {
            totalRows++
            const nameInput = row.querySelector('[data-dynamic-member-form-target="nameInput"]')
            const nikInput = row.querySelector('[data-dynamic-member-form-target="nikInput"]')
            const genderStatus = row.querySelector('[data-dynamic-member-form-target="genderStatus"]')

            // Check if this row is filled (either existing or has valid new data)
            const hasExistingData = row.classList.contains('bg-orange-50/30')
            const hasNewData = nameInput && nameInput.value.trim() !== '' &&
                nikInput && nikInput.value.length === 16

            if (hasExistingData || hasNewData) {
                filledCount++

                // Count women
                if (genderStatus && genderStatus.dataset.gender === 'Perempuan') {
                    womenCount++
                }
            }
        })

        // Update counts
        this.filledCountTarget.textContent = filledCount
        this.totalCountTarget.textContent = totalRows
        this.womenCountTarget.textContent = womenCount

        // Calculate required women (30% ceiling)
        const requiredWomen = filledCount > 0 ? Math.ceil(filledCount * 0.3) : 1
        this.womenRequiredTarget.textContent = requiredWomen

        // Update women status color
        if (womenCount >= requiredWomen) {
            this.womenStatusTarget.classList.remove('text-red-500')
            this.womenStatusTarget.classList.add('text-green-600')
        } else {
            this.womenStatusTarget.classList.remove('text-green-600')
            this.womenStatusTarget.classList.add('text-red-500')
        }

        // Validate save button
        const isValid = filledCount >= 3 && womenCount >= requiredWomen
        this.saveButtonTarget.disabled = !isValid

        // Update add button
        this.addButtonTarget.disabled = totalRows >= this.maxValue
    }
}
