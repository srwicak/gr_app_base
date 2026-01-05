// Map controller for Leaflet.js integration
// Handles interactive map with color-coded markers based on readiness percentage

import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static values = {
        dataUrl: String,
        centerLat: { type: Number, default: -2.5 },  // Indonesia center
        centerLng: { type: Number, default: 118.0 },
        zoom: { type: Number, default: 5 }
    }

    static targets = ["container"]

    connect() {
        // Check if Leaflet is loaded
        if (typeof L === 'undefined') {
            console.warn("Leaflet not loaded yet, waiting...")
            setTimeout(() => this.connect(), 500)
            return
        }
        this.initializeMap()
        this.loadMapData()
    }

    disconnect() {
        if (this.map) {
            this.map.remove()
        }
    }

    initializeMap() {
        // Initialize Leaflet map
        this.map = L.map(this.containerTarget).setView(
            [this.centerLatValue, this.centerLngValue],
            this.zoomValue
        )

        // Add OpenStreetMap tiles
        L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
            attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
            maxZoom: 18
        }).addTo(this.map)

        this.markers = []
    }

    async loadMapData() {
        try {
            const response = await fetch(this.dataUrlValue)
            const data = await response.json()

            this.renderMarkers(data)

            // Hide loading indicator
            const loadingEl = document.getElementById('map-loading')
            if (loadingEl) {
                loadingEl.style.display = 'none'
            }
        } catch (error) {
            console.error("Failed to load map data:", error)
        }
    }

    renderMarkers(locations) {
        // Clear existing markers
        this.markers.forEach(marker => marker.remove())
        this.markers = []

        if (!locations || locations.length === 0) {
            return
        }

        // Add markers for each location
        locations.forEach(location => {
            if (!location.latitude || !location.longitude) {
                return
            }

            const marker = L.circleMarker([location.latitude, location.longitude], {
                radius: 10,
                fillColor: location.color || '#f97316',
                color: '#fff',
                weight: 2,
                opacity: 1,
                fillOpacity: 0.8
            }).addTo(this.map)

            // Safely get readiness value with fallback
            const readiness = (typeof location.readiness === 'number')
                ? location.readiness.toFixed(1)
                : (location.readiness || 0)

            const membersCount = location.members_count || 0
            const status = location.status || '-'

            // Popup content
            const popupContent = `
        <div class="p-2">
          <h3 class="font-bold text-sm mb-1">${location.name || 'Unknown'}</h3>
          <div class="text-xs space-y-1">
            <p>Kesiapan: <span class="font-semibold">${readiness}%</span></p>
            <p>Anggota: <span class="font-semibold">${membersCount}</span></p>
            <p>Status: <span class="capitalize">${status}</span></p>
          </div>
          <a href="${location.url || '#'}" 
             class="block mt-2 text-orange-600 hover:text-orange-800 text-xs font-medium"
             data-turbo-frame="_top">
            Lihat Detail →
          </a>
        </div>
      `

            marker.bindPopup(popupContent)

            // Click handler for navigation
            marker.on('click', () => {
                // Optionally navigate via Turbo
                // Turbo.visit(location.url)
            })

            this.markers.push(marker)
        })

        // Adjust map bounds to show all markers
        if (this.markers.length > 0) {
            const group = new L.featureGroup(this.markers)
            this.map.fitBounds(group.getBounds().pad(0.1))
        }
    }

    // Action to refresh map data
    refresh() {
        this.loadMapData()
    }
}
