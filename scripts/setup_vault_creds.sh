#!/bin/bash

# Load database credentials from Vault
# Usage: source ./scripts/setup_vault_creds.sh
# Or: source ./scripts/setup_vault_creds.sh && ./scripts/migrate_and_verify.sh

set -euo pipefail

# Vault configuration
export VAULT_ADDR=${VAULT_ADDR:-http://10.0.0.7:8200}
VAULT_NAMESPACE=${VAULT_NAMESPACE:-management}
VAULT_PATH=${VAULT_PATH:-secret/database_migrations/gekochtonline-all}

# Check if Vault CLI is available
if ! command -v vault &> /dev/null; then
    echo "Error: vault CLI not found. Install from https://www.vaultproject.io/downloads"
    exit 1
fi

# Check if Vault token is set
if [ -z "${VAULT_TOKEN:-}" ]; then
    echo "Error: VAULT_TOKEN environment variable not set"
    echo "Authenticate with Vault first: vault login"
    exit 1
fi

# Load credentials from Vault
echo "Loading database credentials from Vault ($VAULT_ADDR)..."

CREDS=$(vault kv get -format=json "$VAULT_PATH" 2>/dev/null || true)

if [ -z "$CREDS" ]; then
    echo "Error: Failed to retrieve credentials from Vault at $VAULT_PATH"
    echo "Ensure VAULT_TOKEN is valid and the secret exists"
    exit 1
fi

# Extract credentials using jq
export DB_HOST=$(echo "$CREDS" | jq -r '.data.data.host // empty')
export DB_PORT=$(echo "$CREDS" | jq -r '.data.data.port // "3306"')
export DB_NAME=$(echo "$CREDS" | jq -r '.data.data.database // empty')
export DB_USER=$(echo "$CREDS" | jq -r '.data.data.username // empty')
export DB_PASSWORD=$(echo "$CREDS" | jq -r '.data.data.password // empty')

# Validate that all required credentials are set
if [ -z "$DB_HOST" ] || [ -z "$DB_USER" ] || [ -z "$DB_PASSWORD" ] || [ -z "$DB_NAME" ]; then
    echo "Error: Missing required credentials from Vault"
    echo "Expected fields: host, username, password, database"
    exit 1
fi

echo "Successfully loaded credentials for database: $DB_NAME at $DB_HOST"
