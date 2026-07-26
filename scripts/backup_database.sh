#!/bin/bash

# Backup database before migrations
# Usage: source ./scripts/setup_vault_creds.sh && ./scripts/backup_database.sh
# Or set: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD (required)
#
# Creates timestamped backup file in /tmp/database_backups/

set -euo pipefail

# Validate required environment variables
DB_HOST=${DB_HOST:?Error: DB_HOST env var required}
DB_PORT=${DB_PORT:-3306}
DB_NAME=${DB_NAME:?Error: DB_NAME env var required}
DB_USER=${DB_USER:?Error: DB_USER env var required}
DB_PASSWORD=${DB_PASSWORD:?Error: DB_PASSWORD env var required}

BACKUP_DIR="/tmp/database_backups"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"  # Restrict to owner only (security)

BACKUP_FILE="$BACKUP_DIR/backup_$(date +%Y%m%d_%H%M%S).sql"

echo "Backing up database to $BACKUP_FILE..."
echo "Database: $DB_NAME@$DB_HOST:$DB_PORT"
echo ""

# Create backup via mysqldump (password via stdin)
if echo "$DB_PASSWORD" | mysqldump -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" --password "$DB_NAME" > "$BACKUP_FILE" 2>&1; then
    chmod 600 "$BACKUP_FILE"  # Restrict to owner only (security)
    BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
    echo "Backup succeeded: $BACKUP_FILE ($BACKUP_SIZE)"
    echo "Backup file can be used to restore with: ./scripts/restore_from_backup.sh $BACKUP_FILE"
    exit 0
else
    echo "Error: Backup FAILED"
    rm -f "$BACKUP_FILE"
    exit 1
fi
