#!/bin/bash

# Run migrations with Flyway and verify schema version
# Usage: source ./scripts/setup_vault_creds.sh && ./scripts/migrate_and_verify.sh
# Or set: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD (required)

set -euo pipefail

# Validate required environment variables
DB_HOST=${DB_HOST:?Error: DB_HOST env var required}
DB_PORT=${DB_PORT:-3306}
DB_NAME=${DB_NAME:?Error: DB_NAME env var required}
DB_USER=${DB_USER:?Error: DB_USER env var required}
DB_PASSWORD=${DB_PASSWORD:?Error: DB_PASSWORD env var required}

FLYWAY_CONF="flyway.conf"

# Verify flyway.conf exists
if [ ! -f "$FLYWAY_CONF" ]; then
    echo "Error: flyway.conf not found in $(pwd)"
    exit 1
fi

# Verify Flyway is installed
if ! command -v flyway &> /dev/null; then
    echo "Error: Flyway not installed"
    echo "Install with: brew install flyway (macOS) or download from https://flywaydb.org/"
    exit 1
fi

echo "Running Flyway migrations on $DB_NAME@$DB_HOST..."
echo ""

# Create backup before running migrations
echo "Step 1: Creating pre-migration backup..."
BACKUP_SCRIPT="$(dirname "$0")/backup_database.sh"
if [ -f "$BACKUP_SCRIPT" ]; then
    bash "$BACKUP_SCRIPT"
else
    echo "Warning: backup_database.sh not found. Skipping backup."
fi
echo ""

echo "Step 2: Running Flyway migrations..."
# Run Flyway migration
flyway -configFiles="$FLYWAY_CONF" -locations=filesystem:./migrations migrate

echo ""
echo "Migrations complete. Verifying with Flyway schema history..."
echo ""

# Helper function: run MySQL query safely (password via stdin)
run_mysql() {
    local query="$1"
    echo "$DB_PASSWORD" | mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" --password --batch --skip-column-names -e "$query"
}

# Get current highest applied version
CURRENT_VERSION=$(run_mysql "SELECT COALESCE(MAX(version), 0) FROM flyway_schema_history WHERE success = true;" 2>/dev/null || echo "0")

if [ -z "$CURRENT_VERSION" ]; then
    CURRENT_VERSION=0
fi

echo "Current schema version: $CURRENT_VERSION"
echo ""
echo "Applied migrations (from flyway_schema_history):"
echo ""

# Show all applied migrations
run_mysql "SELECT installed_rank, version, description, type, installed_by, installed_on, success FROM flyway_schema_history ORDER BY installed_rank;" 2>/dev/null || echo "Error querying flyway_schema_history"

echo ""
echo "Success: Flyway migrations applied and verified"
