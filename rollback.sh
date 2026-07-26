#!/bin/bash

# Rollback script for database migrations
# Usage: ./rollback.sh <target_version>
# Examples:
#   ./rollback.sh 0     # Rollback all migrations (clean database)
#   ./rollback.sh 1     # Rollback to version 1 (version 1 stays applied)
#   ./rollback.sh 2     # Rollback to version 2

set -euo pipefail

# Configuration
DB_HOST="${DB_HOST:-10.0.0.20}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-gekochtonline}"
DB_USER="${DB_USER:-}"
DB_PASSWORD="${DB_PASSWORD:-}"
MIGRATIONS_DIR="${MIGRATIONS_DIR:-.}/migrations"

# Validate target version
TARGET_VERSION="${1:-0}"

if ! [[ "$TARGET_VERSION" =~ ^[0-9]+$ ]]; then
    echo "Error: target version must be a number (e.g., 0, 1, 2)"
    exit 1
fi

# Helper function to run MySQL query
run_sql() {
    local query="$1"
    if [ -z "$DB_PASSWORD" ]; then
        mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" -e "$query"
    else
        mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" -e "$query"
    fi
}

# Get current database version
CURRENT_VERSION=$(run_sql "SELECT COALESCE(MAX(version), 0) FROM schema_versions;" 2>/dev/null | tail -1)

echo "Current schema version: $CURRENT_VERSION"
echo "Target schema version: $TARGET_VERSION"

# Check if already at target or earlier
if [ "$CURRENT_VERSION" -le "$TARGET_VERSION" ]; then
    echo "Already at version $TARGET_VERSION or earlier. No rollback needed."
    exit 0
fi

# Rollback each version in REVERSE order
echo "Starting rollback..."
for VERSION in $(seq "$CURRENT_VERSION" -1 $((TARGET_VERSION + 1))); do
    echo "Rolling back version $VERSION..."

    # Find the .down.sql file
    DOWN_FILE=$(find "$MIGRATIONS_DIR" -name "${VERSION}_*.down.sql" | head -1)

    if [ -z "$DOWN_FILE" ]; then
        echo "Error: Downgrade script not found for version $VERSION"
        echo "Expected file pattern: ${VERSION}_*.down.sql"
        exit 1
    fi

    echo "Executing: $DOWN_FILE"

    # Execute the downgrade script
    if [ -z "$DB_PASSWORD" ]; then
        mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" < "$DOWN_FILE"
    else
        mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" < "$DOWN_FILE"
    fi

    echo "Version $VERSION rolled back successfully"
done

# Verify final version
FINAL_VERSION=$(run_sql "SELECT COALESCE(MAX(version), 0) FROM schema_versions;" 2>/dev/null | tail -1)
echo "Rollback complete. Current schema version: $FINAL_VERSION"

if [ "$FINAL_VERSION" -eq "$TARGET_VERSION" ]; then
    echo "Success: Database rolled back to version $TARGET_VERSION"
    exit 0
else
    echo "Error: Rollback did not reach target version. Final version is $FINAL_VERSION"
    exit 1
fi
