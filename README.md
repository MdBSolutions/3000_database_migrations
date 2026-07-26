# 0000_database_migrations

Database schema versioning and migrations using Flyway.

This repository tracks all database schema changes and migrations. It is the **source of truth** for database schema versions.

**Architecture:** Flyway manages all versioning via `flyway_schema_history` table. No custom schema_versions table.

## Quick Start

Load credentials from Vault and run migrations:
```bash
source ./scripts/setup_vault_creds.sh
./scripts/migrate_and_verify.sh
```

Check status:
```bash
source ./scripts/setup_vault_creds.sh
./scripts/check_version.sh
```

## Directory Structure

- `migrations/` — Flyway migration files
  - Format: `V[version]__[description].sql` (e.g., `V001__initial_schema.sql`)
  - Migrations are applied in version order (automatic by Flyway)
  - Community Edition: no undo scripts needed (rollback uses backup/restore)

- `scripts/` — Helper scripts
  - `setup_vault_creds.sh` — Load credentials from Vault (MUST RUN FIRST)
  - `migrate_and_verify.sh` — Create backup, run migrations, verify via Flyway history
  - `check_version.sh` — Check current schema version
  - `backup_database.sh` — Create timestamped backup before migrations
  - `restore_from_backup.sh` — Restore database from backup file
  
- `rollback.sh` — Restore database to a previous state (manual backup selection)

- `flyway.conf` — Flyway configuration (uses env vars for credentials, no hardcoding)

## Migration Strategy

Migrations are run **before** application deployment:

1. Developer commits SQL schema change to `migrations/` folder (UP migration only)
   - Flyway Community Edition does NOT support UNDO migrations
   - Rollback uses backup/restore strategy instead (see below)
2. CI/CD pipeline:
   - Loads credentials from Vault: `source ./scripts/setup_vault_creds.sh`
   - Runs: `./scripts/migrate_and_verify.sh`
   - Applies migration to database via Flyway
   - Tests that application code is compatible
   - Builds application image (e.g., backend:v1.2.3)
   - Updates 0000_k8s_deployments with new image tag
3. Application pod starts (schema already updated)

## Version Mapping

Image tag = database migration version:
- `backend:v1.0.0` = migrations up to `V001__*`
- `backend:v1.1.0` = migrations up to `V002__*`
- `backend:v1.2.0` = migrations up to `V003__*`

Example:
```bash
git log --oneline

45a8c1e Add orders_table (migration V003)
3f2e1d0 Add users_table (migration V002)
2c1b0a9 Initial schema (migration V001)
```

## Credentials & Security

### Vault Integration (REQUIRED)

**Do NOT hardcode production credentials.**

All scripts require credentials from Vault. Load them first:
```bash
# Requires VAULT_TOKEN to be set (user must login first)
source ./scripts/setup_vault_creds.sh
```

This exports: `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`

### Environment Variables

All scripts require these env vars:
```bash
export VAULT_TOKEN=<vault_token>
export VAULT_ADDR=http://10.0.0.7:8200
source ./scripts/setup_vault_creds.sh
```

Or set manually:
```bash
export DB_HOST=10.0.0.20
export DB_PORT=3306
export DB_NAME=gekochtonline
export DB_USER=database1_user
export DB_PASSWORD=<password>
./scripts/migrate_and_verify.sh
```

### Password Safety

All scripts use safe password handling (NOT exposed in `ps aux`):
- Password piped via stdin: `echo "$DB_PASSWORD" | mysql -u user --password ...`
- Never uses `-p"$DB_PASSWORD"` flag

## Running Migrations

### Check Current Status
```bash
source ./scripts/setup_vault_creds.sh
./scripts/check_version.sh
```

Output:
```
Checking Flyway migration status in gekochtonline@10.0.0.20...

Current schema version: 3

Applied migrations (from flyway_schema_history):

1	1	initial_schema	SQL	database1_user	2026-07-26 10:00:00	1
2	2	add_orders_table	SQL	database1_user	2026-07-26 10:01:00	1
3	3	add_product_indexes	SQL	database1_user	2026-07-26 10:01:30	1
```

### Apply Migrations
```bash
source ./scripts/setup_vault_creds.sh
./scripts/migrate_and_verify.sh
```

This:
1. Runs Flyway migration
2. Queries Flyway schema history to verify
3. Shows all applied migrations

### Manual Flyway Command
```bash
source ./scripts/setup_vault_creds.sh
flyway -configFiles=flyway.conf -locations=filesystem:./migrations migrate
```

## Migration File Format

### UP Script Example (`V001__initial_schema.sql`)
```sql
-- Creates tables and indexes
-- Flyway applies this automatically
-- Must be idempotent (safe to run if partially completed)

CREATE TABLE IF NOT EXISTS users (
  id INT PRIMARY KEY AUTO_INCREMENT,
  email VARCHAR(255) NOT NULL UNIQUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS sessions (
  id VARCHAR(255) PRIMARY KEY,
  user_id INT NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(id)
);

CREATE INDEX idx_users_email ON users(email);
```

**Rules:**
- Use `IF NOT EXISTS` to be idempotent
- Safe to run multiple times (no errors if object already exists)
- No manual steps — all logic in SQL
- Handle foreign key constraints

**Note:** Community Edition does NOT support undo scripts (U-prefix). Rollback uses backup/restore instead.

## Rollback Strategy (Backup/Restore)

Flyway Community Edition does NOT support undo scripts. Instead, we use **backup/restore**:

### Automatic Backups
Every time you run migrations, a backup is created automatically:
```bash
source ./scripts/setup_vault_creds.sh
./scripts/migrate_and_verify.sh
# Creates backup in /tmp/database_backups/backup_YYYYMMDD_HHMMSS.sql
# Then applies migrations
```

### Manual Backup
Create a backup anytime:
```bash
source ./scripts/setup_vault_creds.sh
./scripts/backup_database.sh
# Creates backup in /tmp/database_backups/backup_YYYYMMDD_HHMMSS.sql
```

### Restore from Backup
Restore to a previous state:
```bash
source ./scripts/setup_vault_creds.sh
./rollback.sh
# Lists available backups
# Prompts you to select one
# Restores database to that state
```

### Test Rollback and Re-apply
```bash
# Run migrations (creates backup automatically)
source ./scripts/setup_vault_creds.sh
./scripts/migrate_and_verify.sh

# Restore to previous state
./rollback.sh
# Select backup from list

# Re-apply migrations (creates new backup, tests idempotency)
./scripts/migrate_and_verify.sh
```

## Flyway Schema History

Flyway automatically manages `flyway_schema_history` table:

| Column | Description |
|--------|-------------|
| installed_rank | Installation order |
| version | Migration version (V001, V002, etc.) |
| description | Migration description |
| type | SQL, JDBC, etc. |
| script | Filename |
| checksum | Flyway checksum (detects changes) |
| installed_by | Database user who ran it |
| installed_on | When it was applied |
| execution_time | Duration (milliseconds) |
| success | Whether it succeeded |

Query history manually:
```bash
source ./scripts/setup_vault_creds.sh
mysql -h $DB_HOST -u $DB_USER -p$DB_PASSWORD $DB_NAME -e \
  "SELECT version, description, installed_by, installed_on FROM flyway_schema_history ORDER BY version;"
```

## Git Workflow

1. Create feature branch: `git checkout -b feature/add-orders-table`
2. Add migration file:
   - `migrations/V002__add_orders_table.sql` (UP migration only)
3. Test locally:
   ```bash
   source ./scripts/setup_vault_creds.sh
   ./scripts/migrate_and_verify.sh          # Apply migration + verify
   ./rollback.sh                             # Select backup to restore
   ./scripts/migrate_and_verify.sh          # Re-apply (test idempotency)
   ```
4. Commit + push: `git commit -m "Add orders table (V002)"`
5. Create PR (review schema change)
6. Merge to `main` (quality-gate must pass)
7. CI/CD runs migration automatically

## Development

### Local Testing
```bash
# Set up test database
export DB_HOST=localhost
export DB_PORT=3306
export DB_NAME=test_gekochtonline
export DB_USER=root
export DB_PASSWORD=

# Apply migrations (creates backup automatically)
./scripts/migrate_and_verify.sh

# Test rollback
./rollback.sh
# Select backup from list

# Re-apply (test idempotency)
./scripts/migrate_and_verify.sh
```

### Validation
- Each UP migration must be idempotent (use `IF NOT EXISTS`)
- No hardcoded credentials in any file
- Flyway checksum validation enforced (no modifying applied migrations)
- All scripts must work with Vault credentials
- Backups must be readable and restorable
