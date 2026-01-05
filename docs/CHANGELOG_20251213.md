# Perubahan Sistem - Login & Dashboard Enhancement

## Tanggal: 13 Desember 2025

## Ringkasan Perubahan

Implementasi telah diselesaikan untuk mengubah sistem autentikasi dan meningkatkan dashboard dengan hierarki top-down yang lengkap sesuai dengan kriteria sukses baru.

---

## 1. PERUBAHAN AUTENTIKASI

### 1.1 Login Menggunakan User ID (Bukan Email)
- **Sebelum**: Login menggunakan email + password
- **Sesudah**: Login menggunakan user_id + password
- **Format User ID**:
  - Admin: `ADM00001`, `ADM00002`, ...
  - Manager: `MGR00001`, `MGR00002`, ...
  - Staff: `USR00001`, `USR00002`, ...

### 1.2 Random Password Generator
- Password dibuat otomatis saat pembuatan user dengan format:
  - 2 huruf besar (uppercase)
  - 2 huruf kecil (lowercase)
  - 2 angka (digits)
  - 2 karakter spesial (!@#$%)
  - Total: 8 karakter yang di-shuffle
- Creator mendapatkan password tersebut saat pembuatan user melalui `user.generated_password`

### 1.3 Fitur Ganti Password
- Lokasi: Menu Profile → Ganti Password
- URL: `/profile/password/edit`
- Validasi password lama diperlukan
- Password baru minimal 6 karakter

### 1.4 Email Menjadi Opsional
- Email tidak lagi required untuk user
- User dapat login hanya dengan user_id

---

## 2. KRITERIA SUKSES HIERARKI BARU

### 2.1 DPC (Dewan Pimpinan Cabang - Kecamatan)
**Status: LENGKAP** jika:
- ✓ Memiliki minimal 3 anggota
- ✓ Memiliki minimal 1 perempuan
- ✓ Memiliki 3 dokumen yang approved

### 2.2 DPD (Dewan Pimpinan Daerah - Kota/Kabupaten)
**Status: SUKSES** jika:
- ✓ Minimal **50%** dari DPC-nya lengkap
- Contoh: Dari 20 DPC, minimal 10 harus lengkap

### 2.3 DPW (Dewan Pimpinan Wilayah - Provinsi)
**Status: SUKSES** jika:
- ✓ Minimal **75%** dari DPD-nya sukses
- Contoh: Dari 20 DPD, minimal 15 harus sukses

### 2.4 DPP (Dewan Pimpinan Pusat - Nasional)
**Status: SUKSES** jika:
- ✓ **100%** dari DPW-nya sukses
- Contoh: Semua 38 provinsi harus sukses

---

## 3. DASHBOARD TOP-DOWN

### 3.1 Tampilan Dashboard Utama
- DPP: Melihat daftar provinsi (DPW)
- DPW: Melihat daftar kota/kabupaten (DPD)
- DPD: Melihat daftar kecamatan (DPC)
- DPC: Melihat daftar anggota

### 3.2 Fitur Drill-Down
- Klik pada unit untuk melihat detail
- URL: `/dashboard/unit/:id`
- Breadcrumb navigation untuk navigasi kembali
- Security: Hanya bisa melihat unit di bawahnya (top-down access)

### 3.3 Informasi yang Ditampilkan
Untuk setiap unit, dashboard menampilkan:
- **Status Sukses**: Apakah unit memenuhi kriteria (badge hijau/kuning)
- **Progress Bar**: Persentase kelengkapan
- **Statistik Anggota**: Total, perempuan, quota terpenuhi/tidak
- **Statistik Dokumen**: Jumlah approved/required, lengkap/tidak
- **Unit Bawahan**: Jumlah total dan berapa yang sudah lengkap/sukses
- **Tabel/Card List**: Daftar unit bawahan dengan detail lengkap

---

## 4. FILE-FILE YANG DIBUAT/DIUBAH

### 4.1 Migrations
- `db/migrate/20251213060000_add_user_id_to_users.rb`
  - Menambah kolom `user_id`
  - Membuat email optional

### 4.2 Models
- `app/models/user.rb`
  - Generate User ID otomatis
  - Generate random password
  - Metode `change_password!`
  - Override Devise untuk user_id authentication

### 4.3 Services
- `app/services/hierarchy_statistics_service.rb`
  - Service untuk menghitung statistik hierarchy
  - Implementasi kriteria sukses (50%, 75%, 100%)
  - Rekursif calculation untuk nested units

### 4.4 Controllers
- `app/controllers/passwords_controller.rb` (BARU)
  - Handle ganti password
  
- `app/controllers/dashboard_controller.rb` (UPDATED)
  - Method `show_unit` untuk drill-down
  - Menggunakan `HierarchyStatisticsService`
  - Security check dengan `can_manage_unit?`

### 4.5 Views
- `app/views/passwords/edit.html.erb` (BARU)
  - Form ganti password
  
- `app/views/dashboard/index.html.erb` (UPDATED)
  - Dashboard dengan hierarchy statistics
  - Progress bar dengan kriteria sukses
  - Breadcrumb navigation
  
- `app/views/dashboard/show_unit.html.erb` (BARU)
  - Drill-down view untuk child unit
  - Statistik lengkap per unit
  
- `app/views/dashboard/_unit_row_enhanced.html.erb` (BARU)
  - Table row dengan statistik
  
- `app/views/dashboard/_unit_card_enhanced.html.erb` (BARU)
  - Card untuk mobile view
  
- `app/views/dashboard/_member_row.html.erb` (BARU)
  - Table row untuk members (DPC level)
  
- `app/views/dashboard/_member_card.html.erb` (BARU)
  - Card untuk members mobile view
  
- `app/views/devise/sessions/new.html.erb` (UPDATED)
  - Login form menggunakan user_id

### 4.6 Configuration
- `config/routes.rb` (UPDATED)
  - Route untuk password management
  - Route untuk drill-down dashboard
  
- `config/initializers/devise.rb` (UPDATED)
  - `authentication_keys: [:user_id]`
  - `case_insensitive_keys: [:user_id]`
  - `strip_whitespace_keys: [:user_id]`

---

## 5. CARA MENGGUNAKAN

### 5.1 Membuat User Baru
```ruby
user = User.create!(
  full_name: "John Doe",
  role: :admin,
  party_unit: some_unit
)

# Password otomatis di-generate
puts user.generated_password  # Contoh: "AB12cd!@"
# User ID otomatis di-generate  
puts user.user_id  # Contoh: "ADM00001"
```

### 5.2 Login
1. Buka halaman login
2. Masukkan User ID (contoh: `ADM00001`)
3. Masukkan Password yang diberikan saat pembuatan
4. Klik "Masuk"

### 5.3 Ganti Password
1. Login terlebih dahulu
2. Klik menu "Profile" → "Ganti Password"
3. Masukkan password lama
4. Masukkan password baru (min 6 karakter)
5. Konfirmasi password baru
6. Klik "Ubah Password"

### 5.4 Navigasi Dashboard
1. Dashboard utama menampilkan unit sesuai role
2. Klik pada unit untuk drill-down ke detail
3. Lihat statistik lengkap (anggota, dokumen, child units)
4. Breadcrumb untuk navigasi kembali ke parent
5. Badge hijau/kuning menunjukkan status sukses

---

## 6. SECURITY & ACCESS CONTROL

### Top-Down Access Only
- User hanya bisa melihat unit-nya sendiri dan unit di bawahnya
- Tidak bisa melihat unit parent atau unit sejajar (sibling)
- Implementasi: `current_user.can_manage_unit?(unit)`

### Example Access Rights:
- **DPP User**: Bisa lihat semua (DPW, DPD, DPC)
- **DPW User**: Bisa lihat DPD dan DPC di provinsinya
- **DPD User**: Bisa lihat DPC di kota/kabupatennya
- **DPC User**: Hanya bisa lihat anggota di kecamatannya

---

## 7. TESTING

Untuk testing sistem baru:

```bash
# 1. Run migrations
podman compose run --rm web bundle exec rails db:migrate

# 2. Buat test user
podman compose run --rm web bundle exec rails console
```

Di console:
```ruby
# Buat DPP
dpp = PartyUnit.create!(name: "DPP Nasional", unit_type: :dpp)

# Buat user admin
admin = User.create!(
  full_name: "Admin Test",
  role: :admin,
  party_unit: dpp
)

puts "User ID: #{admin.user_id}"
puts "Password: #{admin.generated_password}"

# Login dengan credentials di atas
```

---

## 8. NEXT STEPS

1. ✓ Migration telah berhasil dijalankan
2. ⏳ Testing login dengan user_id
3. ⏳ Testing hierarchy statistics
4. ⏳ Testing drill-down functionality
5. ⏳ Populate sample data untuk testing
6. ⏳ Update user creation form untuk menampilkan generated password

---

## 9. CATATAN PENTING

- **Backward Compatibility**: User lama yang punya email tetap bisa diperbarui
- **Password Security**: Password random di-generate dengan kombinasi yang aman
- **Performance**: Hierarchy calculation menggunakan caching untuk performa optimal
- **UI/UX**: Responsive design untuk desktop dan mobile
- **Accessibility**: Breadcrumb dan clear navigation untuk user experience

---

## Support
Jika ada pertanyaan atau issue, silakan hubungi tim development.
