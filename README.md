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

Using custom script:
```bash
./scripts/migrate.sh
```

## Git Workflow

1. Create feature branch
2. Add migration file: `migrations/NNN_description.sql`
3. Commit + push
4. Create PR (review schema change)
5. Merge to `main`
6. CI/CD runs migration + deploys application

## Rollback

To rollback a migration:
1. Revert commit in Git
2. CI/CD re-runs from previous migration point
3. Application downgrade to previous version

Example:
```bash
git revert 45a8c1e
git push
# CI/CD will rollback to migration 002
```

## Database Target

Default target: `database1` (10.0.0.20)

Credentials: Vault (database1_user, database1_password)
