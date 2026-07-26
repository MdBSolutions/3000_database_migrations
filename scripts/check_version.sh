#!/bin/bash

# Check current database schema version
# Usage: ./scripts/check_version.sh

set -euo pipefail

# Configuration
DB_HOST="${DB_HOST:-10.0.0.20}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-gekochtonline}"
DB_USER="${DB_USER:-}"
DB_PASSWORD="${DB_PASSWORD:-}"

# Run query
if [ -z "$DB_PASSWORD" ]; then
    RESULT=$(mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" -e \
        "SELECT COALESCE(MAX(version), 0) as current_version FROM schema_versions;" 2>/dev/null | tail -1)
else
    RESULT=$(mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" -e \
        "SELECT COALESCE(MAX(version), 0) as current_version FROM schema_versions;" 2>/dev/null | tail -1)
fi

CURRENT_VERSION="${RESULT:-0}"

echo "Current schema version in $DB_NAME@$DB_HOST: $CURRENT_VERSION"

# Show all applied migrations
echo ""
echo "Applied migrations:"

if [ -z "$DB_PASSWORD" ]; then
    mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" -e \
        "SELECT version, description, applied_at, applied_by, execution_time FROM schema_versions ORDER BY version;" 2>/dev/null
else
    mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" -e \
        "SELECT version, description, applied_at, applied_by, execution_time FROM schema_versions ORDER BY version;" 2>/dev/null
fi
