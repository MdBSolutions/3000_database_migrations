# CLAUDE.md - 0000_database_migrations

## Doel

Database schema versioning. Single source of truth voor database schema.

## Eigenaarschap

Database schema eigenaar. Alle migrations worden hier vastgelegd.

## Migration Conventions

1. **Naming**: `NNN_description.sql` (e.g., `001_initial_schema.sql`, `002_add_users.sql`)
2. **Idempotency**: Migrations moeten idempotent zijn (safe to re-run)
3. **Format**: SQL (dialect: MySQL 8.0+)
4. **Order**: Migrations worden in numerieke volgorde toegepast

## Git Workflow

- NOOIT direct naar `main` pushen
- Feature branch > PR > Review > Merge
- Zelfde als application repos (zie globale CLAUDE.md)

## Versioning

Database schema versie = Application image versie:
```
migrations/001_*.sql > image:v1.0.0
migrations/002_*.sql > image:v1.1.0
migrations/003_*.sql > image:v1.2.0
```

CI/CD zorgt dat ze in sync zijn.

## Migration Execution

Before application deployment:
1. Run: `flyway migrate`
2. Database schema up-to-date
3. Application pod start (schema ready)

## Rollback Strategy

To rollback:
1. Revert commit in Git (removes migration)
2. CI/CD re-applies from previous migration
3. Application downgrades to previous version

Example:
```bash
git revert <hash>
# CI/CD: runs previous migrations only
# Application: downgrades automatically via image:tag
```

## Security

- No hardcoded credentials in migrations
- Use parameterized queries where applicable
- Vault provides credentials (database1_user, database1_password)

## Versioning & Rollback

### Schema Versions Table

The `schema_versions` table in every database tracks:
- **version**: Migration number (1, 2, 3, ...)
- **description**: Migration description from filename
- **applied_at**: Timestamp when migration ran
- **applied_by**: Database user who ran it
- **execution_time**: How long migration took (ms)
- **checksum**: SHA256 of migration file (prevent accidental changes)

This table is automatically created by migration 001.

### Migration Pairs: .up.sql and .down.sql

Every migration consists of TWO files:

1. **UP script** (`NNN_description.sql`):
   - Creates tables, columns, indexes
   - Must be idempotent (safe to run if partially completed)
   - Applied by Flyway in numerical order

2. **DOWN script** (`NNN_description.down.sql`):
   - Drops tables, columns, indexes
   - Runs in REVERSE order during rollback
   - Must be idempotent and restore exact previous state
   - Example: if UP adds 3 columns, DOWN must drop all 3

### Rollback Rules

1. **Never modify existing migrations**: The `.down.sql` file is a contract.
   If you change `001_initial_schema.sql`, the rollback path breaks.
   
2. **Down scripts are mandatory**: No `.down.sql` = migration is not rollback-safe.
   Quality-gate will reject.

3. **Reverse order matters**: Downgrade scripts run in reverse version order.
   If migration 3 depends on tables from migration 1, rollback handles it correctly.

4. **Idempotent DOWN scripts**: Like UP scripts, DOWN scripts can be interrupted
   and restarted without corrupting the database.
   Use `IF EXISTS` and handle partial state.

### Testing Rollback

Before merging a migration PR:
```bash
# Test on dev database first
./scripts/migrate_and_verify.sh
# All migrations applied: version should be N

# Test rollback to version 0 (empty database)
./rollback.sh 0
# Database should be empty; schema_versions table removed

# Test re-apply (should work perfectly)
./scripts/migrate_and_verify.sh
```

## Testing

- Migrations tested on dev database first
- Schema validated after migration
- Application compatibility verified before image build
- **Rollback tested**: every PR must include `.down.sql` and rollback must work
