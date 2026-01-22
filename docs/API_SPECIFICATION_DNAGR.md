# Dokumentasi Spesifikasi API DNAGR
## (Daftar Nomor Anggota Gerakan Rakyat)

**Tujuan:** Integrasi data anggota untuk pendaftaran pengurus di GR App.

---

### 1. Autentikasi
Semua request wajib menggunakan **Bearer Token Authentication** pada header untuk menjamin keamanan transmisi data.

*   **Header Name:** `Authorization`
*   **Format:** `Bearer {YOUR_API_KEY}`

---

### 2. Endpoint: Lookup Anggota
Mengambil data detail anggota berdasarkan nomor ID DNAGR.

*   **Method:** `GET`
*   **Endpoint:** `/api/v1/members/{dnagr_number}`

#### Detail Parameter:
| Parameter | Tipe | Lokasi | Deskripsi |
| :--- | :--- | :--- | :--- |
| `dnagr_number` | String | Path | Nomor anggota unik (misal: GR123456) |

---

### 3. Skema Respon (Response Schema)

Respon harus dalam format **JSON**. GR App membutuhkan field-field berikut untuk proses auto-fill pada formulir pendaftaran:

#### Respon Sukses (HTTP 200 OK)
```json
{
  "success": true,
  "data": {
    "dnagr_number": "GR123456",
    "full_name": "NAMA LENGKAP SESUAI KTP",
    "nik": "16 DIGIT NIK",
    "phone": "NOMOR WHATSAPP (AKTIF)",
    "gender": "male / female",
    "status": "active",
    "registered_at": "YYYY-MM-DD"
  }
}
```

**Penjelasan Field:**
*   `full_name`: Digunakan untuk verifikasi identitas resmi.
*   `nik`: **Sangat Penting.** Digunakan untuk menghitung kuota perempuan secara otomatis.
*   `gender`: Memastikan validitas sistem (male/female).
*   `phone`: Digunakan untuk pengiriman notifikasi/kredensial login via WhatsApp.

---

### 4. Penanganan Error (Error Handling)

Pihak API DNAGR diharapkan memberikan status code yang sesuai jika terjadi kendala:

| HTTP Code | Arti | Keterangan |
| :--- | :--- | :--- |
| `401` | Unauthorized | Bearer token salah atau tidak disertakan. |
| `404` | Not Found | Nomor DNAGR tidak ditemukan di database pusat. |
| `429` | Too Many Requests | Terkena limit request (Rate Limiting). |
| `500` | Server Error | Masalah pada server internal DNAGR. |

#### Contoh Respon Error
```json
{
  "success": false,
  "error": "Nomor DNAGR tidak ditemukan"
}
```

---

### 5. Contoh Implementasi Client (Curl)
```bash
curl -X GET "https://api.dnagr.example.com/api/v1/members/GR123456" \
     -H "Authorization: Bearer xxxxxxxx_secret_key_xxxxxxxx" \
     -H "Accept: application/json"
```

---
**Catatan:** Spesifikasi ini dibuat sebagai standar komunikasi data antar tim agar proses pendaftaran pengurus di tingkat DPC dapat berjalan lancar (auto-fill).
