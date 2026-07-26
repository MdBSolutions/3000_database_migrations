# 0000_database_migrations

Database schema versioning and migrations.

This repository tracks all database schema changes and migrations. It is the **source of truth** for database schema versions.

## Directory Structure

- `migrations/` — SQL migration files
  - Format: `NNN_description.sql` (e.g., `001_initial_schema.sql`)
  - Each migration is a single SQL file
  - Migrations are applied in numerical order

## Migration Strategy

Migrations are run **before** application deployment:

1. Developer commits SQL schema change to `migrations/` folder
2. CI/CD pipeline:
   - Runs: `flyway migrate` (or custom migration tool)
   - Applies migration to database
   - Tests that application code is compatible
   - Builds application image (e.g., backend:v1.2.3)
   - Updates 0000_k8s_deployments with new image tag
3. Application pod starts (schema already updated)

## Version Mapping

Image tag = database migration version:
- `backend:v1.0.0` = migrations up to `001_*`
- `backend:v1.1.0` = migrations up to `002_*`
- `backend:v1.2.0` = migrations up to `003_*`

Example:
```bash
git log --oneline

45a8c1e Add orders_table (migration 003)
3f2e1d0 Add users_table (migration 002)
2c1b0a9 Initial schema (migration 001)
```

## Running Migrations

Using Flyway (recommended):
```bash
flyway -configFiles=flyway.conf -locations=filesystem:./migrations migrate
```

Using migration verification script (with schema_versions check):
```bash
./scripts/migrate_and_verify.sh
```

This script runs Flyway and then verifies the schema_versions table to confirm all migrations applied correctly.

## Git Workflow

1. Create feature branch
2. Add migration file: `migrations/NNN_description.sql`
3. Commit + push
4. Create PR (review schema change)
5. Merge to `main`
6. CI/CD runs migration + deploys application

## Database Version Tracking

Every migration is tracked in the `schema_versions` table:

| Column | Type | Description |
|--------|------|-------------|
| version | INT | Migration version number (primary key) |
| description | VARCHAR(255) | Migration description from filename |
| applied_at | TIMESTAMP | When the migration was applied |
| applied_by | VARCHAR(255) | Database user who ran the migration |
| execution_time | INT | How long the migration took (milliseconds) |
| checksum | VARCHAR(64) | SHA256 checksum of migration file (detect changes) |

### Check Current Version

```bash
./scripts/check_version.sh
```

Output:
```
Current schema version in gekochtonline@10.0.0.20: 3
Applied migrations:
+---------+--------------------------------+---------------------+-------------------+----------------+
| version | description                    | applied_at          | applied_by        | execution_time |
+---------+--------------------------------+---------------------+-------------------+----------------+
| 1       | initial_schema                 | 2026-07-26 10:00:00 | database1_user    | 245            |
| 2       | add_orders_table               | 2026-07-26 10:01:00 | database1_user    | 187            |
| 3       | add_product_indexes            | 2026-07-26 10:01:30 | database1_user    | 92             |
+---------+--------------------------------+---------------------+-------------------+----------------+
```

## Rollback Strategy

### Automatic Rollback (Git-based)

To rollback a migration via Git:
```bash
git revert <commit-hash>
git push
# CI/CD will detect removed migration file and rollback database
# Application will downgrade to previous version automatically
```

### Manual Rollback (Script-based)

For emergency rollback or testing:

```bash
# Rollback ALL migrations (clean database)
./rollback.sh 0

# Rollback to specific version (version N stays applied)
./rollback.sh 1    # Rollback to version 1
./rollback.sh 2    # Rollback to version 2
```

### Rollback and Re-apply (for testing)

```bash
# Rollback all
./rollback.sh 0

# Re-apply all migrations
./scripts/migrate_and_verify.sh
```

### How Rollback Works

Each migration file must have a corresponding `.down.sql` downgrade script:
- `migrations/001_initial_schema.sql` (UP - creates tables)
- `migrations/001_initial_schema.down.sql` (DOWN - drops tables)

When you run `./rollback.sh 2`:
1. Find current version (e.g., 5)
2. For each version from 5 down to 3:
   - Execute `NNN_*.down.sql` to undo changes
   - Remove entry from schema_versions
3. Database is now at version 2

**Important:** Always create `.down.sql` files alongside `.up.sql` files. Rollback scripts must:
- Reverse schema changes in exact opposite order
- Drop indexes before tables
- Handle foreign key constraints properly
- Be idempotent (safe to run multiple times)

## Database Target

Default target: `database1` (10.0.0.20)

Credentials: Vault (database1_user, database1_password)
