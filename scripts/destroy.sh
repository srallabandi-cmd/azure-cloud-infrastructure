#!/usr/bin/env bash
# ==============================================================================
# Terraform Destruction Script
# ==============================================================================
# Safely destroys Azure infrastructure with confirmation prompts and
# resource listing before destruction.
#
# Usage:
#   ./scripts/destroy.sh -e <environment> [-f] [-h]
#
# Options:
#   -e  Environment (dev, staging, prod) [required]
#   -f  Force destroy (skip confirmation for non-prod)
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

log_danger() {
    echo -e "${RED}[DANGER]${NC} $1"
}

usage() {
    cat <<EOF
Usage: $(basename "$0") -e <environment> [-f] [-h]

Destroy Azure infrastructure managed by Terraform.

Options:
    -e ENVIRONMENT  Target environment (dev, staging, prod) [required]
    -f              Force destroy (skip confirmation for non-prod environments)
    -h              Show this help message

Examples:
    $(basename "$0") -e dev              # Destroy dev with confirmation
    $(basename "$0") -e dev -f           # Force destroy dev
    $(basename "$0") -e prod             # Destroy prod (requires double confirmation)

EOF
    exit 0
}

validate_environment() {
    local env="$1"
    case "$env" in
        dev|staging|prod)
            return 0
            ;;
        *)
            log_error "Invalid environment: $env"
            exit 1
            ;;
    esac
}

# ==============================================================================
# Parse Arguments
# ==============================================================================

ENVIRONMENT=""
FORCE=false

while getopts "e:fh" opt; do
    case "$opt" in
        e) ENVIRONMENT="$OPTARG" ;;
        f) FORCE=true ;;
        h) usage ;;
        *) usage ;;
    esac
done

if [[ -z "$ENVIRONMENT" ]]; then
    log_error "Environment is required. Use -e <environment>"
    usage
fi

validate_environment "$ENVIRONMENT"

# ==============================================================================
# Configuration
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="$(cd "$SCRIPT_DIR/../terraform" && pwd)"
TFVARS_FILE="$TERRAFORM_DIR/environments/${ENVIRONMENT}.tfvars"

if [[ ! -f "$TFVARS_FILE" ]]; then
    log_error "Environment file not found: $TFVARS_FILE"
    exit 1
fi

# ==============================================================================
# Safety Checks
# ==============================================================================

log_step "Infrastructure Destruction - ${ENVIRONMENT}"

echo ""
log_danger "!!! WARNING: This will DESTROY all infrastructure in the ${ENVIRONMENT} environment !!!"
echo ""

# Extra safety for production
if [[ "$ENVIRONMENT" == "prod" ]]; then
    if [[ "$FORCE" == "true" ]]; then
        log_error "Force flag cannot be used with production environment"
        exit 1
    fi

    echo -e "${RED}========================================${NC}"
    echo -e "${RED}  PRODUCTION ENVIRONMENT DESTRUCTION    ${NC}"
    echo -e "${RED}========================================${NC}"
    echo ""
    log_danger "You are about to destroy PRODUCTION infrastructure."
    log_danger "This action is IRREVERSIBLE and may cause DATA LOSS."
    echo ""
fi

# ==============================================================================
# Initialize Terraform
# ==============================================================================

cd "$TERRAFORM_DIR"

log_step "Initializing Terraform"
terraform init \
    -backend=true \
    -input=false \
    -upgrade 2>&1 | tail -5

log_success "Terraform initialized"

# ==============================================================================
# List Resources to be Destroyed
# ==============================================================================

log_step "Resources to be Destroyed"

# Show current state
log_info "Listing resources in Terraform state..."
echo ""

resource_count=0
while IFS= read -r line; do
    if [[ -n "$line" ]]; then
        echo -e "  ${RED}-${NC} $line"
        resource_count=$((resource_count + 1))
    fi
done < <(terraform state list 2>/dev/null || echo "")

if [[ $resource_count -eq 0 ]]; then
    log_warn "No resources found in Terraform state. Nothing to destroy."
    exit 0
fi

echo ""
log_warn "Total resources to be destroyed: $resource_count"
echo ""

# ==============================================================================
# Destruction Plan
# ==============================================================================

log_step "Generating Destruction Plan"

terraform plan \
    -destroy \
    -var-file="$TFVARS_FILE" \
    -input=false \
    -out="destroy.tfplan" 2>&1

# ==============================================================================
# Confirmation
# ==============================================================================

if [[ "$FORCE" == "false" ]]; then
    echo ""
    read -rp "$(echo -e "${YELLOW}Type the environment name '${ENVIRONMENT}' to confirm destruction: ${NC}")" confirm_env

    if [[ "$confirm_env" != "$ENVIRONMENT" ]]; then
        log_warn "Destruction cancelled - environment name did not match"
        rm -f destroy.tfplan
        exit 0
    fi

    # Double confirmation for production
    if [[ "$ENVIRONMENT" == "prod" ]]; then
        echo ""
        read -rp "$(echo -e "${RED}Type 'DESTROY PRODUCTION' to confirm (last chance): ${NC}")" confirm_prod

        if [[ "$confirm_prod" != "DESTROY PRODUCTION" ]]; then
            log_warn "Production destruction cancelled"
            rm -f destroy.tfplan
            exit 0
        fi
    fi
fi

# ==============================================================================
# Execute Destruction
# ==============================================================================

log_step "Destroying Infrastructure"

terraform apply \
    -input=false \
    "destroy.tfplan"

rm -f destroy.tfplan

echo ""
log_success "Infrastructure in ${ENVIRONMENT} has been destroyed"
echo ""

# ==============================================================================
# Post-Destruction Cleanup
# ==============================================================================

log_step "Post-Destruction Notes"

echo -e "  ${YELLOW}1.${NC} Verify in Azure Portal that all resources are removed"
echo -e "  ${YELLOW}2.${NC} Check for any orphaned resources in the resource group"
echo -e "  ${YELLOW}3.${NC} Soft-deleted Key Vault resources will be purged after retention period"
echo -e "  ${YELLOW}4.${NC} SQL backups may be retained per the configured retention policy"
echo -e "  ${YELLOW}5.${NC} DNS records may take time to propagate deletion"
echo ""
