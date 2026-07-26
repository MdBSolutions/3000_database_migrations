# 0000_database_migrations

Database schema versions. Simple SQL file versioning with metadata tracking.

Each SQL file in `migrations/` represents a database schema version. See `metadata.yaml` for version history.

## Directory Structure

- `migrations/` — SQL schema files
  - `V001__initial_schema.sql` — Initial schema version
  - `V002__description.sql` — Next version (added when needed)
  - Format: `V[NNN]__[description].sql` (e.g., `V001__`, `V002__`)
  - Apply in numeric order

- `metadata.yaml` — Version tracking (reference only)
  - Current version number
  - Previous version (fallback reference)
  - Date and description for each version

## Adding a Migration

1. Create file: `migrations/NNN_description.sql`
   - Example: `migrations/V004__add_payment_table.sql`
   - Use `IF NOT EXISTS` and `IF EXISTS` for idempotency

2. Update `metadata.yaml`:
   ```yaml
   current_version: 4
   previous_version: 3
   last_updated: 2026-07-26
   
   versions:
     4:
       description: "Add payment table"
       date: 2026-07-26
       file: "migrations/V004__add_payment_table.sql"
   ```

3. Commit + merge to main (via develop)

4. CI/CD applies migration to database

## Example Migration File

```sql
-- V004__add_payment_table.sql
-- Add payment table for order processing

CREATE TABLE IF NOT EXISTS payments (
  id INT PRIMARY KEY AUTO_INCREMENT,
  order_id INT NOT NULL,
  amount DECIMAL(10,2),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (order_id) REFERENCES orders(id)
);

CREATE INDEX idx_payments_order_id ON payments(order_id);
```

**Rules:**
- Use `IF NOT EXISTS` for CREATE (idempotent)
- Use `IF EXISTS` for DROP (idempotent)
- Safe to run multiple times
- No manual steps — all logic in SQL

## Version Tracking

Image tags map to database schema version:
- `backend:v1.0.0` = schema version 1
- `backend:v1.1.0` = schema version 2
- `backend:v1.2.0` = schema version 3

Environment metadata (see `0000_k8s_deployments/`):
- `staging/metadata.yaml` — which version is deployed to staging
- `production/metadata.yaml` — which version is deployed to production

## Git Workflow

1. Create feature branch: `git checkout -b feature/add-payment-table`
2. Add migration file to `migrations/`
3. Update `metadata.yaml` with version info
4. Test (apply SQL to dev database, verify idempotency)
5. Commit: `git commit -m "Add payment table (V004)"`
6. Push to develop, create PR to main
7. Merge (quality-gate must pass)
8. CI/CD applies migration automatically
