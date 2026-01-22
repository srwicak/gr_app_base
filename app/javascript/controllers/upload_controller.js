// Stimulus controller for upload progress tracking
// Tracks ActiveStorage direct upload progress and shows visual feedback

import { Controller } from "@hotwired/stimulus"
import { DirectUpload } from "@rails/activestorage"

export default class extends Controller {
    static targets = ["input", "progress", "progressBar", "status"]

    connect() {
        this.inputTarget.addEventListener("change", this.uploadFiles.bind(this))
    }

    uploadFiles(event) {
        const files = Array.from(this.inputTarget.files)
        const allowedTypes = ["application/pdf", "image/jpeg", "image/png", "image/jpg"]
        const maxSize = 2 * 1024 * 1024 // 2MB

        files.forEach(file => {
            if (!allowedTypes.includes(file.type)) {
                this.showError("Hanya file PDF, JPG, atau PNG yang diperbolehkan")
                this.inputTarget.value = ""
                return
            }

            if (file.size > maxSize) {
                this.showError("Ukuran file maksimal adalah 2MB")
                this.inputTarget.value = ""
                return
            }

            this.uploadFile(file)
        })
    }

    uploadFile(file) {
        // Show progress container
        if (this.hasProgressTarget) {
            this.progressTarget.classList.remove("hidden")
        }

        const upload = new DirectUpload(
            file,
            this.inputTarget.dataset.directUploadUrl,
            this
        )

        upload.create((error, blob) => {
            if (error) {
                console.error("Upload failed:", error)
                this.showError(error)
            } else {
                this.addBlobInput(blob)
                this.showSuccess()
            }
        })
    }

    // DirectUpload callback
    directUploadWillStoreFileWithXHR(request) {
        request.upload.addEventListener("progress", event => {
            this.updateProgress(event)
        })
    }

    updateProgress(event) {
        if (!event.lengthComputable) return

        const progress = (event.loaded / event.total) * 100

        if (this.hasProgressBarTarget) {
            this.progressBarTarget.style.width = `${progress}%`
            this.progressBarTarget.setAttribute("aria-valuenow", progress)
        }

        if (this.hasStatusTarget) {
            if (progress === 100) {
                this.statusTarget.textContent = "Processing..."
            } else {
                this.statusTarget.textContent = `Uploading... ${Math.round(progress)}%`
            }
        }
    }

    addBlobInput(blob) {
        const hiddenField = document.createElement("input")
        hiddenField.setAttribute("type", "hidden")
        hiddenField.setAttribute("value", blob.signed_id)
        hiddenField.name = this.inputTarget.name
        this.element.appendChild(hiddenField)
    }

    showSuccess() {
        if (this.hasStatusTarget) {
            this.statusTarget.textContent = "Upload complete!"
            this.statusTarget.classList.remove("text-blue-600")
            this.statusTarget.classList.add("text-green-600")
        }

        // Hide progress after 2 seconds
        setTimeout(() => {
            if (this.hasProgressTarget) {
                this.progressTarget.classList.add("hidden")
            }
        }, 2000)
    }

    showError(error) {
        if (this.hasStatusTarget) {
            this.statusTarget.textContent = `Upload failed: ${error}`
            this.statusTarget.classList.remove("text-blue-600")
            this.statusTarget.classList.add("text-red-600")
        }
    }
}
