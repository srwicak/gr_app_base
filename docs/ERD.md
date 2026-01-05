# Database Schema - Internal Party Registration System

## ERD (Entity Relationship Diagram)

```mermaid
erDiagram
    Region {
        bigint id PK
        string code UK "Kode Kemendagri"
        string name "Nama Wilayah"
        integer region_type "0:Provinsi, 1:Kab/Kota, 2:Kecamatan"
        bigint parent_id FK "Self-referential"
        decimal latitude "Koordinat Lat untuk Peta"
        decimal longitude "Koordinat Long untuk Peta"
        timestamps
    }
    
    PartyUnit {
        bigint id PK
        string name "Nama Unit Partai"
        integer unit_type "0:DPP, 1:DPW, 2:DPD, 3:DPC"
        string region_code "Index - Link ke Region.code"
        bigint region_id FK
        bigint parent_id FK "Self-referential"
        string ancestry "Index - ancestry gem path"
        integer ancestry_depth "Cached depth"
        integer status "0:draft, 1:submitted, 2:verified, 3:rejected"
        integer target_member_count "Target jumlah anggota"
        timestamps
    }
    
    User {
        bigint id PK
        string email UK "Devise authentication"
        string encrypted_password "Devise"
        string full_name
        text nik_encrypted "ActiveRecord::Encryption"
        text phone_encrypted "ActiveRecord::Encryption"
        text address_encrypted "ActiveRecord::Encryption"
        integer role "Enum: admin, manager, staff"
        bigint party_unit_id FK
        integer sign_in_count "Devise trackable"
        datetime current_sign_in_at "Devise trackable"
        datetime last_sign_in_at "Devise trackable"
        string current_sign_in_ip "Devise trackable"
        string last_sign_in_ip "Devise trackable"
        integer failed_attempts "Devise lockable"
        string unlock_token "Devise lockable"
        datetime locked_at "Devise lockable"
        timestamps
    }
    
    Member {
        bigint id PK
        string full_name
        text nik_encrypted "ActiveRecord::Encryption"
        text phone_encrypted "ActiveRecord::Encryption"
        text address_encrypted "ActiveRecord::Encryption"
        date birth_date
        integer gender "0:male, 1:female (parsed from NIK)"
        string position "Jabatan dalam kepengurusan"
        bigint party_unit_id FK
        bigint registered_by_id FK "User yang mendaftarkan"
        timestamps
    }
    
    Document {
        bigint id PK
        string name "Nama dokumen"
        string category "sk_kepengurusan, domisili, rekening"
        integer document_type "Enum sesuai tingkatan"
        integer status "0:pending, 1:approved, 2:rejected"
        date valid_until "Masa berlaku dokumen"
        bigint party_unit_id FK
        bigint uploaded_by_id FK
        timestamps
    }
    
    UnitStatistic {
        bigint id PK
        bigint party_unit_id FK UK
        integer total_members "Counter cache"
        integer total_women "Counter cache"
        integer total_documents "Counter cache"
        integer completed_documents "Counter cache"
        decimal readiness_percentage "Calculated field"
        datetime calculated_at "Last update time"
        timestamps
    }
    
    AuditLog {
        bigint id PK
        string action "create, update, delete, download"
        string resource_type "PartyUnit, Document, Member"
        bigint resource_id
        jsonb changes "Store diff"
        bigint user_id FK
        string ip_address
        timestamps
    }
    
    Region ||--o{ Region : "parent"
    Region ||--o{ PartyUnit : "located_in"
    PartyUnit ||--o{ PartyUnit : "parent"
    PartyUnit ||--o{ User : "manages"
    PartyUnit ||--o{ Member : "has_members"
    PartyUnit ||--o{ Document : "owns_documents"
    PartyUnit ||--|| UnitStatistic : "statistics"
    User ||--o{ Member : "registered"
    User ||--o{ Document : "uploaded"
    User ||--o{ AuditLog : "performed"
```

---

## Table Details

### 1. regions
Master data wilayah Indonesia (Provinsi, Kab/Kota, Kecamatan)

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | bigint | PRIMARY KEY | Auto increment |
| code | string | UNIQUE, NOT NULL, INDEX | Kode wilayah Kemendagri |
| name | string | NOT NULL | Nama wilayah |
| region_type | integer | NOT NULL, INDEX | 0=Provinsi, 1=Kab/Kota, 2=Kecamatan |
| parent_id | bigint | FK to regions.id, INDEX | Parent region |
| latitude | decimal(10,8) | NULL | Koordinat latitude untuk peta |
| longitude | decimal(11,8) | NULL | Koordinat longitude untuk peta |

**Indexes:**
- `index_regions_on_code` (UNIQUE)
- `index_regions_on_parent_id`
- `index_regions_on_region_type`

---

### 2. party_units
Unit struktur partai dari DPP sampai DPC

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | bigint | PRIMARY KEY | Auto increment |
| name | string | NOT NULL | Nama unit (e.g., "DPW Jawa Barat") |
| unit_type | integer | NOT NULL, INDEX | 0=DPP, 1=DPW, 2=DPD, 3=DPC |
| region_code | string | INDEX | Kode wilayah untuk link ke regions |
| region_id | bigint | FK to regions.id, INDEX | Foreign key ke regions |
| parent_id | bigint | FK to party_units.id | Parent unit |
| ancestry | string | INDEX | Ancestry path (gem ancestry) |
| ancestry_depth | integer | DEFAULT 0 | Cached depth untuk performa |
| status | integer | DEFAULT 0, INDEX | 0=draft, 1=submitted, 2=verified, 3=rejected |
| target_member_count | integer | NULL | Target jumlah anggota |

**Indexes:**
- `index_party_units_on_ancestry` (untuk LIKE queries)
- `index_party_units_on_region_id`
- `index_party_units_on_region_code`
- `index_party_units_on_unit_type`
- `index_party_units_on_status`

---

### 3. users
Akun user sistem (Devise)

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | bigint | PRIMARY KEY | Auto increment |
| email | string | UNIQUE, NOT NULL, INDEX | Login email |
| encrypted_password | string | NOT NULL | Devise password |
| full_name | string | NOT NULL | Nama lengkap |
| nik_encrypted | text | NULL | NIK terenkripsi (AR Encryption) |
| phone_encrypted | text | NULL | No HP terenkripsi |
| address_encrypted | text | NULL | Alamat terenkripsi |
| role | integer | NOT NULL, DEFAULT 0 | 0=admin, 1=manager, 2=staff |
| party_unit_id | bigint | FK to party_units.id, INDEX | Unit partai |
| sign_in_count | integer | DEFAULT 0 | Devise trackable |
| current_sign_in_at | datetime | NULL | Devise trackable |
| last_sign_in_at | datetime | NULL | Devise trackable |
| current_sign_in_ip | string | NULL | Devise trackable |
| last_sign_in_ip | string | NULL | Devise trackable |
| failed_attempts | integer | DEFAULT 0 | Devise lockable |
| unlock_token | string | INDEX | Devise lockable |
| locked_at | datetime | NULL | Devise lockable |

**Indexes:**
- `index_users_on_email` (UNIQUE)
- `index_users_on_party_unit_id`
- `index_users_on_unlock_token` (UNIQUE)

---

### 4. members
Data anggota/pengurus partai

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | bigint | PRIMARY KEY | Auto increment |
| full_name | string | NOT NULL | Nama lengkap |
| nik_encrypted | text | NOT NULL | NIK terenkripsi |
| phone_encrypted | text | NULL | No HP terenkripsi |
| address_encrypted | text | NULL | Alamat terenkripsi |
| birth_date | date | NOT NULL | Tanggal lahir |
| gender | integer | NOT NULL | 0=male, 1=female |
| position | string | NOT NULL | Jabatan (Ketua, Sekretaris, dll) |
| party_unit_id | bigint | FK to party_units.id, INDEX | Unit partai |
| registered_by_id | bigint | FK to users.id | User yang input |

**Indexes:**
- `index_members_on_party_unit_id`
- `index_members_on_registered_by_id`
- `index_members_on_gender` (untuk query validasi kuota wanita)

---

### 5. documents
Dokumen upload per unit partai

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | bigint | PRIMARY KEY | Auto increment |
| name | string | NOT NULL | Nama file |
| category | string | NOT NULL, INDEX | sk_kepengurusan, domisili, rekening |
| document_type | integer | NOT NULL | Custom enum per tingkatan |
| status | integer | DEFAULT 0 | 0=pending, 1=approved, 2=rejected |
| valid_until | date | NULL | Masa berlaku dokumen |
| party_unit_id | bigint | FK to party_units.id, INDEX | Unit pemilik |
| uploaded_by_id | bigint | FK to users.id | User uploader |

**Indexes:**
- `index_documents_on_party_unit_id_and_category` (COMPOSITE)
- `index_documents_on_uploaded_by_id`
- `index_documents_on_status`

**ActiveStorage Attachment:**
- `file` (has_one_attached :file)

---

### 6. unit_statistics
Cache tabel untuk dashboard performa

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | bigint | PRIMARY KEY | Auto increment |
| party_unit_id | bigint | FK to party_units.id, UNIQUE INDEX | Unit partai |
| total_members | integer | DEFAULT 0 | Count members |
| total_women | integer | DEFAULT 0 | Count women |
| total_documents | integer | DEFAULT 0 | Count documents |
| completed_documents | integer | DEFAULT 0 | Count approved docs |
| readiness_percentage | decimal(5,2) | DEFAULT 0.0 | Calculated % |
| calculated_at | datetime | NULL | Last calculation |

**Indexes:**
- `index_unit_statistics_on_party_unit_id` (UNIQUE)

---

### 7. audit_logs
Tracking semua aktivitas penting

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | bigint | PRIMARY KEY | Auto increment |
| action | string | NOT NULL | create, update, delete, download |
| resource_type | string | NOT NULL, INDEX | Model name |
| resource_id | bigint | INDEX | Resource ID |
| changes | jsonb | NULL | Data changes (diff) |
| user_id | bigint | FK to users.id, INDEX | User actor |
| ip_address | string | NULL | IP address |

**Indexes:**
- `index_audit_logs_on_resource_type_and_resource_id` (COMPOSITE)
- `index_audit_logs_on_user_id_and_created_at` (COMPOSITE)

---

## Encryption Strategy

**ActiveRecord::Encryption Configuration:**
- Mode: Non-deterministic (untuk security maksimal)
- Keys: Stored in Rails credentials
- Encrypted columns: `nik_encrypted`, `phone_encrypted`, `address_encrypted`

**Note:** Karena non-deterministic, kita tidak bisa search by NIK secara langsung. Untuk search NIK, perlu decrypt di application layer.

---

## Performance Optimization Strategy

### 1. Counter Caches
- `UnitStatistic` di-update via background job atau callback
- Dashboard hanya SELECT tanpa kalkulasi berat

### 2. Ancestry Gem Optimization
- Index pada `ancestry` column untuk fast hierarchy lookup
- Query pattern: `WHERE ancestry LIKE 'parent_id/%'`

### 3. Composite Indexes
- `documents(party_unit_id, category)` untuk filter cepat
- `audit_logs(resource_type, resource_id)` untuk activity lookup

### 4. Read Replicas (Future)
- Dashboard queries bisa route ke read replica
- Write operations ke primary database
