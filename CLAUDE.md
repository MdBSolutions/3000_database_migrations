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

## Testing

- Migrations tested on dev database first
- Schema validated after migration
- Application compatibility verified before image build
