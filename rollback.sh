#!/bin/bash

# Rollback database migrations using Flyway undo
# Usage: source ./scripts/setup_vault_creds.sh && ./rollback.sh [target_version]
# Or set: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD (required)
#
# Examples:
#   ./rollback.sh 0     # Undo all migrations (clean database via Flyway undo)
#   ./rollback.sh 1     # Undo to version 1 (version 1 stays applied)
#   ./rollback.sh 2     # Undo to version 2

set -euo pipefail

# Validate required environment variables
DB_HOST=${DB_HOST:?Error: DB_HOST env var required}
DB_PORT=${DB_PORT:-3306}
DB_NAME=${DB_NAME:?Error: DB_NAME env var required}
DB_USER=${DB_USER:?Error: DB_USER env var required}
DB_PASSWORD=${DB_PASSWORD:?Error: DB_PASSWORD env var required}

FLYWAY_CONF="flyway.conf"
TARGET_VERSION="${1:-0}"

# Validate target version
if ! [[ "$TARGET_VERSION" =~ ^[0-9]+$ ]]; then
    echo "Error: target version must be a number (e.g., 0, 1, 2)"
    exit 1
fi

# Verify Flyway is installed
if ! command -v flyway &> /dev/null; then
    echo "Error: Flyway not installed"
    echo "Install with: brew install flyway (macOS) or download from https://flywaydb.org/"
    exit 1
fi

# Verify flyway.conf exists
if [ ! -f "$FLYWAY_CONF" ]; then
    echo "Error: flyway.conf not found in $(pwd)"
    exit 1
fi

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
echo "Target schema version: $TARGET_VERSION"
echo ""

# Check if already at target or earlier
if [ "$CURRENT_VERSION" -le "$TARGET_VERSION" ]; then
    echo "Already at version $TARGET_VERSION or earlier. No rollback needed."
    exit 0
fi

# Undo migrations: Flyway will undo using U-prefixed migration files
# Undo N versions = current_version - target_version
VERSIONS_TO_UNDO=$((CURRENT_VERSION - TARGET_VERSION))

echo "Using Flyway to undo $VERSIONS_TO_UNDO migration(s)..."
echo "Note: Ensure U[version]__*.sql files (undo migrations) exist for each migration"
echo ""

# Run Flyway undo (requires Flyway Teams/Pro) or use custom U-prefixed scripts
# For community edition, we need to run manual undo scripts
# Flyway will use U-prefixed files automatically if they exist

# List undo migrations that will be executed
echo "Undo migrations to be executed:"
for VERSION in $(seq "$CURRENT_VERSION" -1 $((TARGET_VERSION + 1))); do
    UNDO_FILE=$(find . -name "U${VERSION}__*.sql" 2>/dev/null | head -1)
    if [ -z "$UNDO_FILE" ]; then
        echo "  Version $VERSION: U${VERSION}__*.sql (NOT FOUND - migration cannot be undone)"
    else
        echo "  Version $VERSION: $(basename "$UNDO_FILE")"
    fi
done

echo ""
read -p "Continue with undo? (yes/no) " -n 3 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Rollback cancelled"
    exit 0
fi

# Execute undo migrations in reverse order
echo "Starting undo process..."
for VERSION in $(seq "$CURRENT_VERSION" -1 $((TARGET_VERSION + 1))); do
    UNDO_FILE=$(find . -name "U${VERSION}__*.sql" 2>/dev/null | head -1)

    if [ -z "$UNDO_FILE" ]; then
        echo "Error: Undo script not found for version $VERSION"
        echo "Expected file pattern: U${VERSION}__*.sql"
        exit 1
    fi

    echo "Executing: $(basename "$UNDO_FILE")"

    # Execute undo script safely via MySQL (password via stdin)
    cat "$UNDO_FILE" | (echo "$DB_PASSWORD" | mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" --password)

    # Update flyway_schema_history to mark as undone
    run_mysql "UPDATE flyway_schema_history SET success = false WHERE version = $VERSION LIMIT 1;"

    echo "Version $VERSION undone successfully"
done

# Verify final version
FINAL_VERSION=$(run_mysql "SELECT COALESCE(MAX(version), 0) FROM flyway_schema_history WHERE success = true;" 2>/dev/null || echo "0")

if [ -z "$FINAL_VERSION" ]; then
    FINAL_VERSION=0
fi

echo ""
echo "Undo complete. Current schema version: $FINAL_VERSION"

if [ "$FINAL_VERSION" -eq "$TARGET_VERSION" ]; then
    echo "Success: Database rolled back to version $TARGET_VERSION"
    exit 0
else
    echo "Warning: Final version is $FINAL_VERSION (expected $TARGET_VERSION)"
    exit 1
fi
