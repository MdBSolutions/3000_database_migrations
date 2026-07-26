#!/bin/bash

# Run migrations and verify schema_versions table
# Usage: ./scripts/migrate_and_verify.sh

set -euo pipefail

# Configuration
FLYWAY_CONF="flyway.conf"
DB_HOST="${DB_HOST:-10.0.0.20}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-gekochtonline}"
DB_USER="${DB_USER:-}"
DB_PASSWORD="${DB_PASSWORD:-}"

# Verify flyway.conf exists
if [ ! -f "$FLYWAY_CONF" ]; then
    echo "Error: flyway.conf not found"
    exit 1
fi

echo "Running migrations with Flyway..."

# Run Flyway migration
if command -v flyway &> /dev/null; then
    flyway -configFiles="$FLYWAY_CONF" -locations=filesystem:./migrations migrate
else
    echo "Error: Flyway not installed. Install with: brew install flyway (macOS) or download from https://flywaydb.org/"
    exit 1
fi

echo ""
echo "Migration complete. Verifying schema version..."

# Query current version
if [ -z "$DB_PASSWORD" ]; then
    RESULT=$(mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" -e \
        "SELECT COALESCE(MAX(version), 0) as current_version FROM schema_versions;" 2>/dev/null | tail -1)
else
    RESULT=$(mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" -e \
        "SELECT COALESCE(MAX(version), 0) as current_version FROM schema_versions;" 2>/dev/null | tail -1)
fi

CURRENT_VERSION="${RESULT:-0}"
echo "Current schema version: $CURRENT_VERSION"

# List all applied migrations
echo ""
echo "Applied migrations:"

if [ -z "$DB_PASSWORD" ]; then
    mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" -e \
        "SELECT version, description, applied_at, applied_by, execution_time FROM schema_versions ORDER BY version;" 2>/dev/null
else
    mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" -e \
        "SELECT version, description, applied_at, applied_by, execution_time FROM schema_versions ORDER BY version;" 2>/dev/null
fi

echo ""
echo "Success: Migrations applied and verified"
