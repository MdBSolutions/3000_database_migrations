#!/bin/bash

# Rollback database to a previous state using backup/restore
# (Flyway Community Edition does NOT support undo - we use backup/restore instead)
#
# Usage: source ./scripts/setup_vault_creds.sh && ./rollback.sh
# Or set: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD (required)
#
# This script:
# 1. Lists available backups in /tmp/database_backups/
# 2. Prompts user to select a backup file
# 3. Restores the database to that backup state
# 4. Cleans up Flyway history if needed

set -euo pipefail

# Validate required environment variables
DB_HOST=${DB_HOST:?Error: DB_HOST env var required}
DB_PORT=${DB_PORT:-3306}
DB_NAME=${DB_NAME:?Error: DB_NAME env var required}
DB_USER=${DB_USER:?Error: DB_USER env var required}
DB_PASSWORD=${DB_PASSWORD:?Error: DB_PASSWORD env var required}

BACKUP_DIR="/tmp/database_backups"

# Verify Flyway is installed
if ! command -v flyway &> /dev/null; then
    echo "Warning: Flyway not installed"
    echo "Install with: brew install flyway (macOS) or download from https://flywaydb.org/"
fi

echo "=================================================="
echo "Database Rollback via Backup/Restore"
echo "=================================================="
echo ""
echo "Database: $DB_NAME@$DB_HOST:$DB_PORT"
echo ""

# Check if backup directory exists
if [ ! -d "$BACKUP_DIR" ]; then
    echo "Error: No backups found. Backup directory does not exist: $BACKUP_DIR"
    echo ""
    echo "Create a backup with: ./scripts/backup_database.sh"
    exit 1
fi

# List available backups
BACKUP_FILES=()
while IFS= read -r file; do
    BACKUP_FILES+=("$file")
done < <(find "$BACKUP_DIR" -name "backup_*.sql" -type f | sort -r)

if [ ${#BACKUP_FILES[@]} -eq 0 ]; then
    echo "Error: No backup files found in $BACKUP_DIR"
    echo ""
    echo "Create a backup with: ./scripts/backup_database.sh"
    exit 1
fi

echo "Available backups:"
echo ""
for i in "${!BACKUP_FILES[@]}"; do
    FILE_SIZE=$(du -h "${BACKUP_FILES[$i]}" | cut -f1)
    FILE_TIME=$(date -r "${BACKUP_FILES[$i]}" '+%Y-%m-%d %H:%M:%S')
    echo "  $((i+1))) $(basename "${BACKUP_FILES[$i]}") ($FILE_SIZE) - $FILE_TIME"
done

echo ""

# Only prompt if running interactively (TTY attached)
if [ -t 0 ]; then
    read -p "Select backup to restore (1-${#BACKUP_FILES[@]}, or 'q' to quit): " -r CHOICE

    if [[ "$CHOICE" =~ ^[Qq]$ ]] || [ -z "$CHOICE" ]; then
        echo "Rollback cancelled"
        exit 0
    fi

    if ! [[ "$CHOICE" =~ ^[0-9]+$ ]] || [ "$CHOICE" -lt 1 ] || [ "$CHOICE" -gt ${#BACKUP_FILES[@]} ]; then
        echo "Error: Invalid selection"
        exit 1
    fi

    SELECTED_BACKUP="${BACKUP_FILES[$((CHOICE-1))]}"
else
    # Non-interactive mode: use most recent backup
    echo "Running in non-interactive mode. Using most recent backup: $(basename "${BACKUP_FILES[0]}")"
    SELECTED_BACKUP="${BACKUP_FILES[0]}"
fi

echo ""
echo "Selected backup: $(basename "$SELECTED_BACKUP")"
echo ""

# Restore using the restore script
RESTORE_SCRIPT="$(dirname "$0")/scripts/restore_from_backup.sh"
if [ -f "$RESTORE_SCRIPT" ]; then
    bash "$RESTORE_SCRIPT" "$SELECTED_BACKUP"
else
    echo "Error: restore_from_backup.sh not found"
    exit 1
fi
