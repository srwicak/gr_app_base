# GR App - Internal Party Registration System

Sistem registrasi internal untuk persiapan verifikasi partai politik di Indonesia dengan hierarki DPP → DPW → DPD → DPC.

## Tech Stack

- **Framework:** Ruby on Rails 8.0
- **Database:** PostgreSQL 16
- **Background Jobs:** SolidQueue (Rails 8 native)
- **Caching:** SolidCache with Redis
- **Frontend:** Tailwind CSS, Hotwire (Turbo & Stimulus)
- **Authentication:** Devise (with lockable, timeoutable, trackable)
- **Authorization:** Pundit
- **Hierarchy:** Ancestry gem
- **Containerization:** Docker & Docker Compose

## Features

- **Strict Hierarchy Management:** DPP → DPW (38) → DPD (514) → DPC (7285)
- **Security First:** ActiveRecord Encryption for NIK, phone, address
- **Real-time Dashboard:** Map visualization with readiness percentage
- **Mobile First:** Responsive UI for DPC-level users on mobile devices
- **Bulk Document Download:** Background job processing with SolidQueue
- **Audit Logging:** Track all critical operations
- **NIK Validation:** Auto-parse gender from NIK digit 7-8

## Quick Start

### Prerequisites

- Docker Desktop
- Docker Compose

### Setup

1. **Clone and setup:**
   ```bash
   cd /Users/srwicaksono/prj/gr_app
   cp .env.example .env
   ```

2. **Generate encryption keys:**
   ```bash
   bin/rails db:encryption:init
   ```
   This will output three keys. Copy them for next step.

3. **Edit `.env` file:**
   - Set `RAILS_MASTER_KEY` (will be generated after Rails init)
   - Set `POSTGRES_PASSWORD`
   - Set `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY` (from step 2)
   - Set `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY` (from step 2)
   - Set `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT` (from step 2)

4. **Build and run:**
   ```bash
   docker compose build
   docker compose up -d
   ```

5. **Setup database:**
   ```bash
   docker compose exec web rails db:create db:migrate
   ```

6. **Access application:**
   - Web: http://localhost:3000
   - Rails Console: `docker compose exec web rails c`

## Project Structure

```
gr_app/
├── app/
│   ├── models/          # ActiveRecord models
│   ├── controllers/     # Controllers
│   ├── views/           # Views with Turbo Frames
│   ├── jobs/            # SolidQueue background jobs
│   ├── policies/        # Pundit authorization policies
│   └── services/        # Service objects
├── config/
│   ├── database.yml     # PostgreSQL + SolidQueue config
│   └── credentials/     # Encrypted credentials
├── db/
│   ├── migrate/         # Database migrations
│   └── seeds/           # Seed data (wilayah Indonesia)
├── docker/
│   └── init-db.sql      # PostgreSQL initialization
└── docs/
    └── ERD.md           # Database schema documentation
```

## Database Schema

See [docs/ERD.md](docs/ERD.md) for complete ERD and schema documentation.

### Key Tables:
- `regions` - Master wilayah Indonesia
- `party_units` - Hierarki DPP/DPW/DPD/DPC (with ancestry)
- `users` - Akun user (Devise + encrypted fields)
- `members` - Data anggota/pengurus
- `documents` - Upload dokumen
- `unit_statistics` - Cache untuk dashboard
- `audit_logs` - Activity tracking

## Development

### Running tests:
```bash
docker compose exec web rails test
```

### Rails console:
```bash
docker compose exec web rails c
```

### View logs:
```bash
docker compose logs -f web
```

### Reset database:
```bash
docker compose exec web rails db:reset
```

## Deployment

### Using Kamal (Recommended)
```bash
gem install kamal
kamal setup
kamal deploy
```

## Security

- **Encryption:** NIK, phone, address encrypted with ActiveRecord::Encryption
- **Authentication:** Devise with account lockout after failed attempts
- **Authorization:** Pundit policies enforce hierarchy boundaries
- **Session Timeout:** Auto logout after inactivity
- **Audit Logs:** All critical actions logged with IP tracking

## License

Internal use only.
