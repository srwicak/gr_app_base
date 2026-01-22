# Laporan Masalah Integrasi API DNAGR
## Sistem Registrasi Anggota GR App

**Tanggal:** 5 Januari 2026
**Status:** Penting / Perlu Tindakan Segera

---

### 1. Pendahuluan
Dokumen ini merangkum masalah teknis dan operasional terkait integrasi API DNAGR (Daftar Nomor Anggota Gerakan Rakyat) dalam aplikasi internal GR App. Dokumentasi ini disiapkan untuk bahan presentasi koordinasi antar tim teknis.

### 2. Status Implementasi Saat Ini
*   **Fitur Sync:** Sudah tersedia tombol "Sync" pada formulir pendaftaran anggota di tingkat DPC.
*   **Mode Operasi:** Saat ini aplikasi masih berjalan menggunakan **Mock Data / Development Mode** karena beberapa kendala pada environment Production.
*   **Service Layer:** Logika integrasi sudah dipisahkan dalam `DnagrService` menggunakan Faraday client.

### 3. Ringkasan Masalah Utama (Key Issues)

#### A. Kendala Konektivitas & Latensi (Performance)
*   **Masalah:** Waktu respon dari server DNAGR seringkali melebihi ambang batas (timeout > 10 detik).
*   **Dampak:** Pengguna di daerah dengan koneksi lambat (DPC Remote) mengalami kegagalan sinkronisasi yang berulang.
*   **Status:** Masih sering terjadi `Faraday::TimeoutError`.

#### B. Ketidaksesuaian Format Data (Data Discrepancy)
*   **Masalah:** Data nama dan NIK dari DNAGR terkadang tidak sesuai dengan format yang dibutuhkan oleh Verifikasi Kemenkumham (misalnya: penggunaan gelar, singkatan, atau perbedaan digit NIK).
*   **Dampak:** Validasi "Women Quota" yang berbasis NIK menjadi tidak akurat jika data dasar dari DNAGR salah.

#### C. Masalah Autentikasi & Keamanan (Security)
*   **Masalah:** Belum adanya `API_KEY` production yang stabil. Saat ini integrasi masih bergantung pada kredensial sementara.
*   **Dampak:** Risiko kebocoran data anggota jika API diakses tanpa enkripsi/autentikasi yang ketat di level jaringan.
*   **Kepatuhan:** Penyesuaian dengan UU Pelindungan Data Pribadi (UU PDP) nomor 27 tahun 2022 mewajibkan enkripsi data NIK selama transmisi.

#### D. Skalabilitas (Rate Limiting)
*   **Masalah:** Belum ada kejelasan mengenai limit request harian dari pihak penyedia API DNAGR.
*   **Dampak:** Potensi "Service Unavailable" saat pendaftaran massal dilakukan serentak oleh seluruh DPC se-Indonesia.

### 4. Usulan Solusi (Proposed Solutions)

1.  **Implementasi Layer Caching:** Menggunakan `SolidCache` untuk menyimpan data DNAGR yang sudah pernah di-lookup, mengurangi beban request ke API pusat.
2.  **Circuit Breaker:** Implementasi mekanisme untuk menghentikan request sementara jika API DNAGR terdeteksi sedang down (agar tidak membebani server aplikasi).
3.  **Standarisasi Data:** Penambahan logika pembersihan data (data cleansing) pada `DnagrService` sebelum data disimpan ke database internal.
4.  **Dedicated VPN/Interconnect:** Mengusulkan jalur komunikasi khusus antara server GR App dan server DNAGR untuk menjamin kecepatan dan keamanan.

### 5. Poin Penting untuk Presentasi
> *Berikut adalah poin-poin singkat yang bisa langsung dimasukkan ke dalam slide:*

*   **Slide 1: Tantangan Sinkronisasi**
    - API DNAGR adalah sumber data tunggal, namun reliabilitas masih di angka < 85%.
*   **Slide 2: Dampak ke Operasional**
    - DPC tidak bisa menyelesaikan input pengurus jika API gagal/slow.
    - Syarat mutlak Verifikasi Kemenkumham bergantung pada validitas data ini.
*   **Slide 3: Roadmap Teknis**
    - Migrasi dari Mock ke Production API (Target: Minggu ini).
    - Optimalisasi performa dengan Caching.

---
**Disusun Oleh:** Antigravity AI (Lead Technical Assistant)
**Untuk:** Tim Teknis & Stakeholder GR App
