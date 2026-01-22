import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = [
        "tbody", "row", "addButton", "saveButton",
        "filledCount", "totalCount", "womenCount", "womenRequired", "womenStatus",
        "nameInput", "nikInput", "phoneInput", "genderStatus", "positionInput",
        "dnagrInput", "syncButton", "nikError", "errorContainer", "errorList"
    ]

    static values = {
        max: Number
    }

    connect() {
        this.recalculateState()
        this.validateAll()
    }

    recalculateState() {
        this.positionCounts = {
            "Wakil Ketua": 0,
            "Wakil Sekretaris": 0,
            "Wakil Bendahara": 0
        }

        let maxIdx = 2

        // Find all rows and update state
        const rows = this.element.querySelectorAll('tbody tr')
        rows.forEach(row => {
            const posInput = row.querySelector('input[name*="[position]"]')
            if (posInput) {
                const pos = posInput.value
                if (this.positionCounts.hasOwnProperty(pos)) {
                    this.positionCounts[pos]++
                }

                // Extract unique index from name like members[3][position]
                const name = posInput.getAttribute('name')
                const match = name.match(/members\[(\d+)\]/)
                if (match) {
                    const idx = parseInt(match[1])
                    if (idx > maxIdx) maxIdx = idx
                }
            }
        })

        this.nextIndex = maxIdx + 1
    }

    // DNAGR Sync - Fetch data from DNAGR API
    async syncDnagr(event) {
        event.preventDefault()

        const button = event.target.closest('button')
        const row = button.closest('tr')
        const dnagrInput = row.querySelector('[data-dynamic-member-form-target="dnagrInput"]')
        const nameInput = row.querySelector('[data-dynamic-member-form-target="nameInput"]')
        const nikInput = row.querySelector('[data-dynamic-member-form-target="nikInput"]')
        const phoneInput = row.querySelector('[data-dynamic-member-form-target="phoneInput"]')

        const dnagrNumber = dnagrInput?.value?.trim()

        if (!dnagrNumber) {
            alert('Masukkan nomor DNAGR terlebih dahulu')
            return
        }

        // Show loading state
        const originalText = button.innerHTML
        button.innerHTML = `
            <svg class="w-3 h-3 animate-spin" fill="none" viewBox="0 0 24 24">
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                <path class="opacity-75" fill="currentColor" d="m4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
            </svg>
        `
        button.disabled = true

        try {
            const response = await fetch(`/dnagr_lookups/${encodeURIComponent(dnagrNumber)}`, {
                method: 'GET',
                headers: {
                    'Accept': 'application/json',
                    'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]')?.content
                }
            })

            const result = await response.json()

            if (result.success && result.data) {
                // Populate fields
                if (nameInput && result.data.full_name) {
                    nameInput.value = result.data.full_name
                }
                if (nikInput && result.data.nik) {
                    nikInput.value = result.data.nik
                    // Trigger NIK parsing
                    this.parseNikForInput(nikInput)
                }
                if (phoneInput && result.data.phone) {
                    phoneInput.value = result.data.phone
                }

                // Show success
                button.classList.remove('bg-blue-600', 'hover:bg-blue-700')
                button.classList.add('bg-green-600', 'hover:bg-green-700')
                button.innerHTML = `
                    <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"/>
                    </svg>
                    OK
                `

                // Reset after 2 seconds
                setTimeout(() => {
                    button.classList.remove('bg-green-600', 'hover:bg-green-700')
                    button.classList.add('bg-blue-600', 'hover:bg-blue-700')
                    button.innerHTML = originalText
                    button.disabled = false
                }, 2000)
            } else {
                throw new Error(result.error || 'Gagal mengambil data DNAGR')
            }
        } catch (error) {
            console.error('DNAGR sync error:', error)

            // Show error
            button.classList.remove('bg-blue-600', 'hover:bg-blue-700')
            button.classList.add('bg-red-600', 'hover:bg-red-700')
            button.innerHTML = `
                <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"/>
                </svg>
                Error
            `

            alert(error.message || 'Gagal mengambil data dari DNAGR')

            // Reset after 2 seconds
            setTimeout(() => {
                button.classList.remove('bg-red-600', 'hover:bg-red-700')
                button.classList.add('bg-blue-600', 'hover:bg-blue-700')
                button.innerHTML = originalText
                button.disabled = false
            }, 2000)
        }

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
        <div class="flex flex-col gap-2">
          <div class="flex gap-1">
            <input type="text" 
                   name="members[${idx}][dnagr_number]" 
                   placeholder="No DNAGR"
                   data-dynamic-member-form-target="dnagrInput"
                   class="flex-1 px-2 py-1.5 border border-blue-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500 text-xs font-mono text-gray-700 placeholder-gray-400 bg-blue-50">
            <button type="button" 
                    data-action="click->dynamic-member-form#syncDnagr"
                    data-dynamic-member-form-target="syncButton"
                    class="px-2 py-1.5 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors text-xs font-medium flex items-center gap-1"
                    title="Sinkronisasi data dari DNAGR">
              <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"/>
              </svg>
              Sync
            </button>
          </div>
          <input type="text" 
                 name="members[${idx}][full_name]" 
                 placeholder="Nama sesuai KTP"
                 data-action="input->dynamic-member-form#validateAll"
                 data-dynamic-member-form-target="nameInput"
                 class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-orange-500 focus:border-orange-500 text-sm font-medium text-gray-900 placeholder-gray-400">
        </div>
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
        this.parseNikForInput(event.target)
        this.validateAll()
    }

    parseNikForInput(input) {
        const nik = input.value
        const row = input.closest('tr')
        const genderStatus = row.querySelector('[data-dynamic-member-form-target="genderStatus"]')
        const nikError = row.querySelector('[data-dynamic-member-form-target="nikError"]')

        if (nik.length === 16) {
            const dayCode = parseInt(nik.substring(6, 8))
            const isWoman = dayCode > 40
            const gender = isWoman ? 'Perempuan' : 'Laki-laki'

            genderStatus.textContent = isWoman ? 'P' : 'L'
            genderStatus.className = `inline-flex items-center px-2 py-0.5 rounded text-xs font-medium ${isWoman ? 'bg-pink-100 text-pink-800' : 'bg-blue-100 text-blue-800'}`
            genderStatus.dataset.gender = gender

            // Remote check
            this.checkNikRemote(nik, input, nikError)
        } else {
            genderStatus.textContent = '...'
            genderStatus.className = 'text-gray-400 text-xs'
            delete genderStatus.dataset.gender
            if (nikError) nikError.classList.add('hidden')
        }
    }

    async checkNikRemote(nik, input, errorElement) {
        try {
            const unitId = document.location.pathname.split('/')[2] // Fallback or use data attribute
            const response = await fetch(`/party_units/${unitId}/members/check_nik?nik=${nik}`)
            const data = await response.json()

            if (!data.valid) {
                input.classList.add('border-red-500')
                if (errorElement) {
                    errorElement.textContent = data.message
                    errorElement.classList.remove('hidden')
                }
                input.dataset.serverDuplicate = "true"
            } else {
                input.classList.remove('border-red-500')
                if (errorElement) errorElement.classList.add('hidden')
                delete input.dataset.serverDuplicate
            }
            this.validateAll()
        } catch (e) {
            console.error("NIK check failed", e)
        }
    }

    validateAll() {
        let filledCount = 0
        let womenCount = 0
        let totalRows = 0
        let allRowsFilled = true
        const niks = new Set()
        let hasDuplicateNik = false

        this.rowTargets.forEach(row => {
            totalRows++
            const nameInput = row.querySelector('[data-dynamic-member-form-target="nameInput"]')
            const nikInput = row.querySelector('[data-dynamic-member-form-target="nikInput"]')
            const genderStatus = row.querySelector('[data-dynamic-member-form-target="genderStatus"]')

            // Get NIK for duplication check
            let nik = null
            const nikError = row.querySelector('[data-dynamic-member-form-target="nikError"]')

            if (row.classList.contains('bg-orange-50/30')) {
                // Existing member: NIK is masked
            } else if (nikInput) {
                nik = nikInput.value.trim()
                if (nik.length === 16) {
                    if (niks.has(nik)) {
                        hasDuplicateNik = true
                        nikInput.classList.add('border-red-500')
                        if (nikError) {
                            nikError.textContent = 'NIK ganda di form'
                            nikError.classList.remove('hidden')
                        }
                    } else {
                        niks.add(nik)
                        // Only remove error if there is NO server duplicate error
                        if (nikInput.dataset.serverDuplicate !== "true") {
                            nikInput.classList.remove('border-red-500')
                            if (nikError) nikError.classList.add('hidden')
                        }
                    }
                } else if (nik.length > 0) {
                    if (nikInput.dataset.serverDuplicate !== "true") {
                        if (nikError) nikError.classList.add('hidden')
                    }
                }
            }

            // Check if this row is completely filled
            const isExisting = row.classList.contains('bg-orange-50/30')
            const isNewFilled = nameInput && nameInput.value.trim() !== '' &&
                nikInput && nikInput.value.trim().length === 16

            if (isExisting || isNewFilled) {
                filledCount++
            } else {
                allRowsFilled = false
            }

            // Count women (Independent of row completion status for better UX)
            if (genderStatus) {
                // Check dataset.gender first (set by JS or ERB)
                const isFemale = genderStatus.dataset.gender === 'Perempuan' ||
                    genderStatus.textContent.trim() === 'Perempuan' ||
                    genderStatus.textContent.trim() === 'P';

                if (isFemale) {
                    womenCount++
                }
            }
        })

        // Update counts
        if (this.hasFilledCountTarget) this.filledCountTarget.textContent = filledCount
        if (this.hasTotalCountTarget) this.totalCountTarget.textContent = totalRows
        if (this.hasWomenCountTarget) this.womenCountTarget.textContent = womenCount

        // Calculate required women
        // 1-3 -> 1
        // 4-6 -> 2
        // 7-9 -> 3
        let requiredWomen = 1
        if (totalRows >= 7) {
            requiredWomen = 3
        } else if (totalRows >= 4) {
            requiredWomen = 2
        }

        if (this.hasWomenRequiredTarget) this.womenRequiredTarget.textContent = requiredWomen

        // Update women status color
        if (this.hasWomenStatusTarget) {
            if (womenCount >= requiredWomen) {
                this.womenStatusTarget.classList.remove('text-red-500')
                this.womenStatusTarget.classList.add('text-green-600')
            } else {
                this.womenStatusTarget.classList.remove('text-green-600')
                this.womenStatusTarget.classList.add('text-red-500')
            }
        }

        // Validate save button
        // Must meet:
        // 1. Minimum 3 members
        // 2. Women quota met
        // 3. All visible rows are filled (no partial rows)
        // 4. No duplicate NIKs (form-level & server-level)

        let hasServerDuplicate = false
        this.nikInputTargets.forEach(input => {
            if (input.dataset.serverDuplicate === "true") hasServerDuplicate = true
        })

        const isValid = filledCount >= 3 &&
            womenCount >= requiredWomen &&
            allRowsFilled &&
            !hasDuplicateNik &&
            !hasServerDuplicate

        if (this.hasSaveButtonTarget) {
            this.saveButtonTarget.disabled = !isValid

            // Update error container and messages
            if (this.hasErrorContainerTarget && this.hasErrorListTarget) {
                if (isValid) {
                    this.errorContainerTarget.classList.add('hidden')
                } else {
                    const errors = []
                    if (filledCount < 3) errors.push(`Minimal harus mengisi 3 pengurus inti (KSB)`)
                    if (womenCount < requiredWomen) errors.push(`Kurang ${requiredWomen - womenCount} anggota perempuan (min ${requiredWomen})`)
                    if (!allRowsFilled) errors.push(`Ada baris yang belum terisi lengkap (Nama & NIK 16 digit wajib)`)
                    if (hasDuplicateNik) errors.push(`Terdapat NIK yang ganda di dalam form`)
                    if (hasServerDuplicate) errors.push(`Ada NIK yang sudah terdaftar di unit lain (cek label merah di kolom NIK)`)

                    this.errorListTarget.innerHTML = errors.map(err => `<li>${err}</li>`).join('')
                    this.errorContainerTarget.classList.remove('hidden')
                }
            }

            // Fallback: Tooltip title
            if (!isValid) {
                if (!allRowsFilled) {
                    this.saveButtonTarget.title = "Lengkapi semua data anggota"
                } else if (hasDuplicateNik || hasServerDuplicate) {
                    this.saveButtonTarget.title = "Terdapat NIK ganda"
                } else if (womenCount < requiredWomen) {
                    this.saveButtonTarget.title = `Kurang ${requiredWomen - womenCount} anggota perempuan`
                } else {
                    this.saveButtonTarget.title = "Data belum lengkap"
                }
            } else {
                this.saveButtonTarget.title = "Simpan Data"
            }
        }

        // Update add button
        if (this.hasAddButtonTarget) this.addButtonTarget.disabled = totalRows >= this.maxValue
    }
}
