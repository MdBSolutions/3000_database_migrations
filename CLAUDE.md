# CLAUDE.md - 0000_database_migrations

## Purpose

Database schema versioning. Single source of truth for database schema versions.

## Ownership

Database schema owner. All migrations tracked in `migrations/` directory and documented in `metadata.yaml`.

## Architecture: Simple Metadata-Only Versioning

Each SQL file in `migrations/` represents one schema version. Metadata is tracked in `metadata.yaml` for reference only (no automation).

**Why simple?**
- No external tools (no Flyway)
- No backup/restore complexity
- Just SQL files + metadata
- Version tracking purely for reference

## Migration Naming Convention

1. **Naming (simple order-based):**
   - `V[version]__[description].sql` (e.g., `V001__initial_schema.sql`, `V002__add_orders.sql`)
   - Version numbers start at 001 and increment
   - Double underscore `__` separates version from description

2. **Idempotency (REQUIRED):**
   - Use `IF NOT EXISTS` for CREATE statements
   - Use `IF EXISTS` for DROP statements
   - Safe to run multiple times

3. **Format:** SQL (MySQL 8.0+ dialect)

4. **Order:** Apply migrations in numeric order (manual or CI/CD script)

## Adding a New Migration

1. Create file: `migrations/NNN_description.sql`
   - Example: `migrations/004_add_payment_table.sql`

2. Update `metadata.yaml`:
   - Increment `current_version`
   - Copy old `current_version` to `previous_version`
   - Add new version entry with description + date + file

3. Commit + merge to main (via develop)

4. CI/CD applies migration (runs SQL files in order against database)

## Version Tracking (Reference Only)

`metadata.yaml` documents:
- Current schema version (highest applied)
- Previous version (fallback reference)
- When each version was created
- Description of each version

This is for human reference only — no automation depends on it.

**Image ↔ Database Compatibility:** For tracking which application image version is compatible with which database schema version, see `0000_compatibility_matrix` repository.

## Git Workflow

- Never push directly to `main`
- Feature branch -> PR -> Review -> Merge to develop -> PR to main
- Standard workflow (see global CLAUDE.md)

## Environment Variables

Migrations are applied by CI/CD or deployment scripts using:
- `DB_HOST` — database hostname
- `DB_PORT` — database port (default 3306)
- `DB_NAME` — database name
- `DB_USER` — database user
- `DB_PASSWORD` — database password

Credentials sourced from:
- Production: HashiCorp Vault
- Development: local environment or .env file

## Testing

- SQL syntax validated before commit
- Applied to dev database first
- Idempotency tested (run twice, same result)
- Application compatibility verified before image build
