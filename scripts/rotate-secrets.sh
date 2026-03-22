#!/usr/bin/env bash
# ==============================================================================
# Key Vault Secret Rotation Script
# ==============================================================================
# Rotates secrets stored in Azure Key Vault including:
# - SQL admin password
# - Application secrets
# - API keys
#
# Usage:
#   ./scripts/rotate-secrets.sh -v <vault-name> [-s <secret-name>] [-a] [-h]
#
# Options:
#   -v  Key Vault name [required]
#   -s  Specific secret to rotate (default: all rotatable secrets)
#   -a  Rotate all secrets
#   -l  List secrets in the vault
#   -h  Show help
# ==============================================================================

set -euo pipefail

# ==============================================================================
# Color Definitions
# ==============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# ==============================================================================
# Functions
# ==============================================================================

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "\n${CYAN}=== $1 ===${NC}\n"
}

usage() {
    cat <<EOF
Usage: $(basename "$0") -v <vault-name> [-s <secret-name>] [-a] [-l] [-h]

Rotate secrets in Azure Key Vault.

Options:
    -v VAULT_NAME   Key Vault name [required]
    -s SECRET_NAME  Specific secret to rotate
    -a              Rotate all rotatable secrets
    -l              List all secrets in the vault
    -h              Show this help message

Rotatable Secrets:
    sql-admin-password       SQL Server administrator password
    sql-connection-string    SQL connection string (updated after password rotation)

Examples:
    $(basename "$0") -v kv-myproject-prod -l                     # List secrets
    $(basename "$0") -v kv-myproject-prod -s sql-admin-password  # Rotate SQL password
    $(basename "$0") -v kv-myproject-prod -a                     # Rotate all

EOF
    exit 0
}

generate_password() {
    local length="${1:-32}"
    # Generate a strong password with mixed characters
    local password
    password=$(openssl rand -base64 48 | tr -dc 'A-Za-z0-9!@#$%&*()-_=+' | head -c "$length")

    # Ensure complexity requirements are met
    local has_upper has_lower has_digit has_special
    has_upper=$(echo "$password" | grep -c '[A-Z]' || true)
    has_lower=$(echo "$password" | grep -c '[a-z]' || true)
    has_digit=$(echo "$password" | grep -c '[0-9]' || true)
    has_special=$(echo "$password" | grep -c '[!@#$%&*()-_=+]' || true)

    if [[ $has_upper -eq 0 ]] || [[ $has_lower -eq 0 ]] || [[ $has_digit -eq 0 ]] || [[ $has_special -eq 0 ]]; then
        # Retry if complexity requirements not met
        generate_password "$length"
        return
    fi

    echo "$password"
}

list_secrets() {
    local vault_name="$1"
    log_step "Secrets in Key Vault: $vault_name"

    local secrets
    secrets=$(az keyvault secret list \
        --vault-name "$vault_name" \
        --query '[].{Name:name, Enabled:attributes.enabled, Created:attributes.created, Updated:attributes.updated, Expires:attributes.expires}' \
        --output table 2>/dev/null)

    if [[ -z "$secrets" ]]; then
        log_warn "No secrets found in vault: $vault_name"
        return
    fi

    echo "$secrets"
    echo ""

    # Show expiring secrets
    log_info "Checking for expiring secrets..."
    local expiring
    expiring=$(az keyvault secret list \
        --vault-name "$vault_name" \
        --query "[?attributes.expires!=null && attributes.expires<='$(date -u -d '+30 days' '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || date -u -v+30d '+%Y-%m-%dT%H:%M:%SZ')'].{Name:name, Expires:attributes.expires}" \
        --output table 2>/dev/null || echo "")

    if [[ -n "$expiring" ]] && [[ "$expiring" != *"Name"*"---"* || $(echo "$expiring" | wc -l) -gt 2 ]]; then
        log_warn "Secrets expiring within 30 days:"
        echo "$expiring"
    else
        log_success "No secrets expiring within 30 days"
    fi
}

rotate_sql_password() {
    local vault_name="$1"

    log_step "Rotating SQL Admin Password"

    # Generate new password
    local new_password
    new_password=$(generate_password 32)
    log_info "Generated new password (length: ${#new_password})"

    # Get current secret metadata
    local current_version
    current_version=$(az keyvault secret show \
        --vault-name "$vault_name" \
        --name "sql-admin-password" \
        --query "id" -o tsv 2>/dev/null || echo "")

    if [[ -n "$current_version" ]]; then
        log_info "Current secret version found"
    fi

    # Calculate expiration (1 year from now)
    local expiry_date
    expiry_date=$(date -u -d '+365 days' '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || date -u -v+365d '+%Y-%m-%dT%H:%M:%SZ')

    # Update the secret in Key Vault
    log_info "Storing new password in Key Vault..."
    az keyvault secret set \
        --vault-name "$vault_name" \
        --name "sql-admin-password" \
        --value "$new_password" \
        --content-type "password" \
        --expires "$expiry_date" \
        --tags "RotatedBy=script" "RotatedAt=$(date -u '+%Y-%m-%dT%H:%M:%SZ')" \
        --output none

    log_success "SQL admin password updated in Key Vault"

    # Attempt to update the SQL Server password
    log_info "Searching for SQL servers to update..."

    local sql_servers
    sql_servers=$(az sql server list \
        --query '[].{Name:name, ResourceGroup:resourceGroup}' \
        --output tsv 2>/dev/null || echo "")

    if [[ -n "$sql_servers" ]]; then
        while IFS=$'\t' read -r server_name resource_group; do
            if [[ -n "$server_name" ]]; then
                log_info "Updating password for SQL server: $server_name"
                az sql server update \
                    --name "$server_name" \
                    --resource-group "$resource_group" \
                    --admin-password "$new_password" \
                    --output none 2>/dev/null && \
                    log_success "Password updated for: $server_name" || \
                    log_warn "Could not update password for: $server_name (may require manual update)"
            fi
        done <<< "$sql_servers"
    else
        log_warn "No SQL servers found. Password only updated in Key Vault."
        log_info "Manually update the SQL server password if needed."
    fi

    # Update connection string
    rotate_sql_connection_string "$vault_name" "$new_password"
}

rotate_sql_connection_string() {
    local vault_name="$1"
    local password="$2"

    log_info "Updating SQL connection string..."

    # Get current connection string to extract server and database info
    local current_conn_string
    current_conn_string=$(az keyvault secret show \
        --vault-name "$vault_name" \
        --name "sql-connection-string" \
        --query "value" -o tsv 2>/dev/null || echo "")

    if [[ -z "$current_conn_string" ]]; then
        log_warn "No existing connection string found. Skipping connection string update."
        return
    fi

    # Extract components from existing connection string
    local server database user_id
    server=$(echo "$current_conn_string" | grep -oP 'Server=tcp:\K[^,]+' || echo "")
    database=$(echo "$current_conn_string" | grep -oP 'Initial Catalog=\K[^;]+' || echo "")
    user_id=$(echo "$current_conn_string" | grep -oP 'User ID=\K[^;]+' || echo "")

    if [[ -n "$server" ]] && [[ -n "$database" ]] && [[ -n "$user_id" ]]; then
        local new_conn_string="Server=tcp:${server},1433;Initial Catalog=${database};Persist Security Info=False;User ID=${user_id};Password=${password};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"

        az keyvault secret set \
            --vault-name "$vault_name" \
            --name "sql-connection-string" \
            --value "$new_conn_string" \
            --content-type "connection-string" \
            --tags "RotatedBy=script" "RotatedAt=$(date -u '+%Y-%m-%dT%H:%M:%SZ')" \
            --output none

        log_success "SQL connection string updated"
    else
        log_warn "Could not parse existing connection string. Manual update required."
    fi
}

rotate_secret() {
    local vault_name="$1"
    local secret_name="$2"

    case "$secret_name" in
        sql-admin-password)
            rotate_sql_password "$vault_name"
            ;;
        sql-connection-string)
            log_warn "Connection string is automatically updated when rotating sql-admin-password"
            log_info "Use: $(basename "$0") -v $vault_name -s sql-admin-password"
            ;;
        *)
            log_error "Unknown secret: $secret_name"
            log_info "Rotatable secrets: sql-admin-password"
            exit 1
            ;;
    esac
}

rotate_all() {
    local vault_name="$1"

    log_step "Rotating All Secrets in: $vault_name"

    local rotatable_secrets=("sql-admin-password")

    for secret in "${rotatable_secrets[@]}"; do
        log_info "Checking if secret exists: $secret"
        if az keyvault secret show --vault-name "$vault_name" --name "$secret" &>/dev/null; then
            rotate_secret "$vault_name" "$secret"
        else
            log_warn "Secret not found: $secret (skipping)"
        fi
    done

    log_success "All secret rotations completed"
}

# ==============================================================================
# Parse Arguments
# ==============================================================================

VAULT_NAME=""
SECRET_NAME=""
ROTATE_ALL=false
LIST_SECRETS=false

while getopts "v:s:alh" opt; do
    case "$opt" in
        v) VAULT_NAME="$OPTARG" ;;
        s) SECRET_NAME="$OPTARG" ;;
        a) ROTATE_ALL=true ;;
        l) LIST_SECRETS=true ;;
        h) usage ;;
        *) usage ;;
    esac
done

if [[ -z "$VAULT_NAME" ]]; then
    log_error "Key Vault name is required. Use -v <vault-name>"
    usage
fi

# ==============================================================================
# Prerequisites Check
# ==============================================================================

if ! command -v az &> /dev/null; then
    log_error "Azure CLI is not installed"
    exit 1
fi

if ! az account show &> /dev/null; then
    log_error "Not logged into Azure. Run 'az login' first."
    exit 1
fi

# Verify vault exists and is accessible
if ! az keyvault show --name "$VAULT_NAME" &>/dev/null; then
    log_error "Key Vault '$VAULT_NAME' not found or not accessible"
    exit 1
fi

# ==============================================================================
# Main
# ==============================================================================

if [[ "$LIST_SECRETS" == "true" ]]; then
    list_secrets "$VAULT_NAME"
    exit 0
fi

if [[ "$ROTATE_ALL" == "true" ]]; then
    rotate_all "$VAULT_NAME"
    exit 0
fi

if [[ -n "$SECRET_NAME" ]]; then
    rotate_secret "$VAULT_NAME" "$SECRET_NAME"
    exit 0
fi

log_error "No action specified. Use -s <secret>, -a (all), or -l (list)"
usage
