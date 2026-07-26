# CLAUDE.md - 0000_database_migrations

## Doel

Database schema versioning via Flyway. Single source of truth voor database schema.

## Eigenaarschap

Database schema eigenaar. Alle migrations worden hier vastgelegd. Flyway beheert versioning automatisch.

## Architecture: Flyway-Only Versioning

Seit 26-07-2026: **Removed custom `schema_versions` table.** Flyway manages all version tracking via `flyway_schema_history`.

**Rationale:**
- Eliminates dual versioning (schema_versions + flyway_schema_history)
- Flyway's history table is battle-tested in production
- Simpler codebase, fewer failure points
- Each script (check_version.sh, migrate_and_verify.sh, rollback.sh) queries flyway_schema_history exclusively

## Migration Conventions

1. **Naming** (Flyway standard):
   - UP: `V[version]__[description].sql` (e.g., `V001__initial_schema.sql`, `V002__add_users.sql`)
   - Migration files must use `__` (double underscore) as separator
   - Note: Community Edition does NOT support U-prefixed (undo) migrations
   
2. **Idempotency**: Migrations moeten idempotent zijn (safe to re-run)
   - Use `IF NOT EXISTS` for CREATE statements
   - Use `IF EXISTS` for DROP statements
   - Handle partial state gracefully

3. **Format**: SQL (dialect: MySQL 8.0+)

4. **Order**: Flyway applies migrations in version order (automatic)

## Rollback Strategy (Community Edition)

Flyway Community Edition does NOT support undo (`U`-prefix migrations). Instead, we use **backup/restore**:

1. **Before migrations**: `./scripts/backup_database.sh` creates a timestamped SQL backup
2. **If rollback needed**: `./rollback.sh` restores from a previous backup
3. **After restore**: Re-run `./scripts/migrate_and_verify.sh` from known-good migration version

This is more reliable than database-level undo:
- Backup is the source of truth (not Flyway's state table)
- Restore handles complex schema states gracefully
- No Teams/Pro license required

## Credentials & Security

### Vault Integration

**Do NOT hardcode production credentials in scripts or config.**

Load credentials from Vault:
```bash
source ./scripts/setup_vault_creds.sh
```

This script:
1. Requires valid VAULT_TOKEN (user must login first)
2. Fetches secrets from `secret/database_migrations/gekochtonline-all`
3. Extracts: `host`, `port`, `database`, `username`, `password`
4. Exports as environment variables: `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`

Required environment before running any script:
```bash
export VAULT_TOKEN=<token>
export VAULT_ADDR=http://10.0.0.7:8200
source ./scripts/setup_vault_creds.sh
./scripts/migrate_and_verify.sh
```

### Password Handling

All scripts use safe password handling:
- **NOT**: `mysql -u user -p"password"` (exposes password in `ps aux`)
- **YES**: pipe password via stdin: `echo "password" | mysql -u user --password ...`

## Git Workflow

- NOOIT direct naar `main` pushen
- Feature branch > PR > Review > Merge
- Zelfde als application repos (zie globale CLAUDE.md)

## Versioning & History

### Flyway Schema History Table

Flyway automatically creates and maintains `flyway_schema_history`:

| Column | Type | Description |
|--------|------|-------------|
| installed_rank | INT | Order of installation (auto-incrementing) |
| version | INT | Migration version number |
| description | VARCHAR(255) | Migration description from filename |
| type | VARCHAR(20) | Migration type (SQL, JDBC, etc.) |
| script | VARCHAR(1000) | Migration filename |
| checksum | INT | Flyway checksum (detect changes) |
| installed_by | VARCHAR(100) | Database user who ran the migration |
| installed_on | TIMESTAMP | When the migration ran |
| execution_time | INT | How long it took (milliseconds) |
| success | BOOLEAN | Whether the migration succeeded |

### UP Migrations Only

With Community Edition, each migration has ONE file:

1. **UP script** (`V[version]__[description].sql`):
   - Creates tables, columns, indexes
   - Must be idempotent (safe to run if partially completed)
   - Applied by Flyway in version order

**No UNDO scripts needed.** Rollback uses backup/restore instead (see below).

### Migration Rules

1. **Never modify existing migrations**: Flyway checksums will detect changes.
   If you change an already-applied migration, Flyway will fail validation.
   
2. **Idempotency required**: UP scripts must handle partial state.
   - Use `IF NOT EXISTS` to avoid errors if re-run
   - Use `IF EXISTS` for DROP statements
   
3. **No manual steps**: All migration logic must be in SQL (no stored procedures or triggers needed)

### Testing Rollback (Backup/Restore)

Before merging a migration PR:
```bash
# Load credentials
source ./scripts/setup_vault_creds.sh

# Test on dev database first
./scripts/migrate_and_verify.sh
# Creates backup automatically, applies migrations, Flyway history updated

# Test restore (rolls back to state before migrations)
./rollback.sh
# Select backup to restore from list

# Test re-apply (idempotency check)
./scripts/migrate_and_verify.sh
# Should succeed, schema restored, new backup created
```

## Running Migrations

### Automated (CI/CD)
```bash
source ./scripts/setup_vault_creds.sh && ./scripts/migrate_and_verify.sh
```

### Manual
```bash
source ./scripts/setup_vault_creds.sh
flyway -configFiles=flyway.conf -locations=filesystem:./migrations migrate
```

### Check Status
```bash
source ./scripts/setup_vault_creds.sh && ./scripts/check_version.sh
```

### Rollback
```bash
source ./scripts/setup_vault_creds.sh && ./rollback.sh [target_version]
```

## Testing

- Migrations tested on dev database first
- Schema validated after migration via Flyway history
- Application compatibility verified before image build
- **Undo tested**: every PR must include `U[version]__.sql` and undo must restore exact previous state
- **No manual steps**: all actions automated via scripts
