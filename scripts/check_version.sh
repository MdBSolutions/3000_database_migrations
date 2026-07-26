#!/bin/bash

# Check current Flyway migration status
# Usage: source ./scripts/setup_vault_creds.sh && ./scripts/check_version.sh
# Or set: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD (required)

set -euo pipefail

# Validate required environment variables
DB_HOST=${DB_HOST:?Error: DB_HOST env var required}
DB_PORT=${DB_PORT:-3306}
DB_NAME=${DB_NAME:?Error: DB_NAME env var required}
DB_USER=${DB_USER:?Error: DB_USER env var required}
DB_PASSWORD=${DB_PASSWORD:?Error: DB_PASSWORD env var required}

# Helper function: run MySQL query safely (password via stdin)
run_mysql() {
    local query="$1"
    echo "$DB_PASSWORD" | mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" --password --batch --skip-column-names -e "$query"
}

# Query Flyway schema history
echo "Checking Flyway migration status in $DB_NAME@$DB_HOST..."
echo ""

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
