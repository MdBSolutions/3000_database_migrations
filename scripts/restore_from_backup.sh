#!/bin/bash

# Restore database from backup (manual rollback)
# Usage: source ./scripts/setup_vault_creds.sh && ./scripts/restore_from_backup.sh <backup_file>
# Or set: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD (required)
#
# Example:
#   ./scripts/restore_from_backup.sh /tmp/database_backups/backup_20260726_143000.sql

set -euo pipefail

# Validate arguments
BACKUP_FILE="${1:?Usage: $0 <backup_file>}"

# Validate required environment variables
DB_HOST=${DB_HOST:?Error: DB_HOST env var required}
DB_PORT=${DB_PORT:-3306}
DB_NAME=${DB_NAME:?Error: DB_NAME env var required}
DB_USER=${DB_USER:?Error: DB_USER env var required}
DB_PASSWORD=${DB_PASSWORD:?Error: DB_PASSWORD env var required}

# Validate backup file exists
if [ ! -f "$BACKUP_FILE" ]; then
    echo "Error: Backup file not found: $BACKUP_FILE"
    exit 1
fi

BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)

echo "WARNING: This will OVERWRITE your entire database!"
echo ""
echo "Backup file: $BACKUP_FILE ($BACKUP_SIZE)"
echo "Target database: $DB_NAME@$DB_HOST:$DB_PORT"
echo ""

# Only prompt if running interactively (TTY attached)
if [ -t 0 ]; then
    read -p "Restore database from this backup? (yes/no): " -r REPLY
    if [[ ! $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
        echo "Restore cancelled"
        exit 0
    fi
else
    # Non-interactive mode: auto-proceed (CI/CD safety check should happen before this script)
    echo "Running in non-interactive mode. Proceeding with restore..."
fi

echo ""
echo "Restoring database from $BACKUP_FILE..."

# Restore via MySQL (password via stdin)
# Use process substitution to pipe both password and backup SQL to mysql
if { echo "$DB_PASSWORD"; cat "$BACKUP_FILE"; } | mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" --password 2>&1; then
    echo "Restore succeeded"
    echo "Database $DB_NAME is now restored to the state in the backup"
    exit 0
else
    echo "Error: Restore FAILED"
    exit 1
fi
