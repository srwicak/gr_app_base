# ActiveRecord Encryption Setup

## Overview

Aplikasi ini menggunakan **ActiveRecord Encryption** (Rails 7+) untuk mengenkripsi data sensitif seperti:
- NIK (Nomor Induk Kependudukan)
- Nomor telepon
- Alamat

## Setup Encryption Keys

### 1. Generate Keys

Rails menyediakan command untuk generate encryption keys secara otomatis:

```bash
bin/rails db:encryption:init
```

Output akan seperti ini:

```
Add this entry to the credentials of the target environment: 

active_record_encryption:
  primary_key: ZD0Dpnz5KNif4X19J6sR2OyRoz6dHEwt
  deterministic_key: ZHPiclII1XZQyXrpDiqAc9VjiqB3vcIO
  key_derivation_salt: pFzs9JwYuwE4lRfG2ogy2f0hePz7TWIS
```

### 2. Store Keys

Ada 2 cara menyimpan encryption keys:

#### Option A: Environment Variables (Recommended for Docker)

Edit file `.env` dan tambahkan keys:

```bash
# ActiveRecord Encryption Keys
ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=ZD0Dpnz5KNif4X19J6sR2OyRoz6dHEwt
ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=ZHPiclII1XZQyXrpDiqAc9VjiqB3vcIO
ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=pFzs9JwYuwE4lRfG2ogy2f0hePz7TWIS
```

**Jangan commit file `.env` ke Git!** File ini sudah ada di `.gitignore`.

#### Option B: Rails Credentials (Production)

Untuk production, gunakan Rails encrypted credentials:

```bash
EDITOR="code --wait" bin/rails credentials:edit
```

Tambahkan di dalam file credentials:

```yaml
active_record_encryption:
  primary_key: ZD0Dpnz5KNif4X19J6sR2OyRoz6dHEwt
  deterministic_key: ZHPiclII1XZQyXrpDiqAc9VjiqB3vcIO
  key_derivation_salt: pFzs9JwYuwE4lRfG2ogy2f0hePz7TWIS
```

Kemudian update `config/initializers/active_record_encryption.rb` untuk load dari credentials.

### 3. Configuration Files

Keys akan di-load oleh file berikut:

- `config/initializers/active_record_encryption.rb` - Load keys dari ENV variables
- `config/application.rb` - Additional encryption settings

## Usage in Models

Untuk mengenkripsi fields di model, gunakan `encrypts`:

```ruby
class User < ApplicationRecord
  # Non-deterministic encryption (default, more secure)
  encrypts :nik_encrypted, :phone_encrypted, :address_encrypted, deterministic: false
end
```

### Deterministic vs Non-Deterministic

- **Non-deterministic (default):** Lebih aman, tapi tidak bisa di-query dengan `WHERE`
- **Deterministic:** Bisa di-query, tapi kurang aman

Contoh:

```ruby
# Non-deterministic - TIDAK bisa query exact match
encrypts :nik, deterministic: false
user = User.find_by(nik: "1234567890123456") # ❌ Tidak akan work

# Deterministic - bisa query exact match
encrypts :email, deterministic: true
user = User.find_by(email: "user@example.com") # ✅ Will work
```

## Migration Guidance

### Existing Data

Jika sudah ada data lama yang belum dienkripsi, Rails bisa handle dengan setting:

```ruby
# config/application.rb
config.active_record.encryption.support_unencrypted_data = true
```

Ini akan:
1. Membaca data lama (unencrypted) tanpa error
2. Otomatis encrypt saat update
3. Gradually migrate data ke encrypted

### Encrypt Existing Data

Untuk encrypt data yang sudah ada:

```ruby
# In Rails console or rake task
User.find_each do |user|
  user.save! # Will trigger encryption
end
```

## Security Best Practices

### ✅ DO:
- Generate keys dengan `bin/rails db:encryption:init`
- Store keys di environment variables atau Rails credentials
- Rotate keys secara berkala (minimal setahun sekali)
- Backup keys dengan aman
- Gunakan deterministic encryption hanya jika perlu query

### ❌ DON'T:
- Hard-code keys di code
- Commit `.env` atau keys ke Git
- Share keys via chat/email
- Gunakan keys yang sama untuk dev dan production
- Hapus keys lama saat rotate (butuh untuk decrypt data lama)

## Key Rotation

Untuk rotate encryption keys (recommended yearly):

1. Generate new keys:
   ```bash
   bin/rails db:encryption:init
   ```

2. Add as secondary keys di config:
   ```ruby
   config.active_record.encryption.previous = [{
     primary_key: "OLD_PRIMARY_KEY",
     deterministic_key: "OLD_DETERMINISTIC_KEY",
     key_derivation_salt: "OLD_SALT"
   }]
   ```

3. Re-encrypt all data dengan task:
   ```ruby
   # lib/tasks/encryption.rake
   task reencrypt: :environment do
     User.find_each(&:save!)
     Member.find_each(&:save!)
   end
   ```

## Troubleshooting

### Error: `ActiveRecord::Encryption::Errors::Configuration`

**Cause:** Encryption keys tidak ditemukan

**Fix:** 
1. Pastikan `.env` file ada
2. Pastikan keys sudah di-set di `.env`
3. Restart Rails server

### Error: `ActiveRecord::Encryption::Errors::Decryption`

**Cause:** Keys tidak match dengan data yang encrypted

**Fix:**
1. Pastikan menggunakan keys yang sama dengan saat encrypt
2. Jika keys hilang, data tidak bisa di-decrypt
3. Restore keys dari backup

### Data tidak ter-encrypt setelah save

**Cause:** Model belum declare `encrypts`

**Fix:**
```ruby
class User < ApplicationRecord
  encrypts :nik_encrypted, :phone_encrypted, :address_encrypted
end
```

## Resources

- [Rails Encryption Guide](https://guides.rubyonrails.org/active_record_encryption.html)
- [API Documentation](https://api.rubyonrails.org/classes/ActiveRecord/Encryption.html)
