#!/usr/bin/env bash
# ==============================================================================
# Terraform Deployment Script
# ==============================================================================
# Validates, plans, and applies Terraform infrastructure changes.
#
# Usage:
#   ./scripts/deploy.sh -e <environment> [-a] [-d] [-h]
#
# Options:
#   -e  Environment (dev, staging, prod) [required]
#   -a  Auto-approve apply (skip confirmation)
#   -d  Dry run (plan only, no apply)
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
Usage: $(basename "$0") -e <environment> [-a] [-d] [-h]

Deploy Azure infrastructure using Terraform.

Options:
    -e ENVIRONMENT  Target environment (dev, staging, prod) [required]
    -a              Auto-approve apply (skip confirmation prompt)
    -d              Dry run mode (plan only, do not apply)
    -h              Show this help message

Examples:
    $(basename "$0") -e dev              # Plan and apply with confirmation
    $(basename "$0") -e prod -d          # Dry run for production
    $(basename "$0") -e staging -a       # Auto-approve staging deployment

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
            log_error "Valid environments: dev, staging, prod"
            exit 1
            ;;
    esac
}

check_prerequisites() {
    log_step "Checking Prerequisites"

    # Check Terraform
    if ! command -v terraform &> /dev/null; then
        log_error "Terraform is not installed. Please install Terraform >= 1.5.0"
        exit 1
    fi
    local tf_version
    tf_version=$(terraform version -json | grep -o '"terraform_version":"[^"]*"' | cut -d'"' -f4)
    log_info "Terraform version: $tf_version"

    # Check Azure CLI
    if ! command -v az &> /dev/null; then
        log_error "Azure CLI is not installed. Please install Azure CLI >= 2.50.0"
        exit 1
    fi
    local az_version
    az_version=$(az version --query '"azure-cli"' -o tsv 2>/dev/null || echo "unknown")
    log_info "Azure CLI version: $az_version"

    # Check Azure login
    if ! az account show &> /dev/null; then
        log_error "Not logged into Azure. Please run 'az login' first."
        exit 1
    fi
    local subscription
    subscription=$(az account show --query name -o tsv)
    log_info "Azure subscription: $subscription"

    log_success "All prerequisites met"
}

# ==============================================================================
# Parse Arguments
# ==============================================================================

ENVIRONMENT=""
AUTO_APPROVE=false
DRY_RUN=false

while getopts "e:adh" opt; do
    case "$opt" in
        e) ENVIRONMENT="$OPTARG" ;;
        a) AUTO_APPROVE=true ;;
        d) DRY_RUN=true ;;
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
PLAN_FILE="$TERRAFORM_DIR/${ENVIRONMENT}.tfplan"

if [[ ! -f "$TFVARS_FILE" ]]; then
    log_error "Environment file not found: $TFVARS_FILE"
    exit 1
fi

# ==============================================================================
# Main Deployment
# ==============================================================================

log_step "Deploying to: ${ENVIRONMENT}"
log_info "Terraform directory: $TERRAFORM_DIR"
log_info "Variables file: $TFVARS_FILE"
log_info "Auto-approve: $AUTO_APPROVE"
log_info "Dry run: $DRY_RUN"

check_prerequisites

# Change to Terraform directory
cd "$TERRAFORM_DIR"

# Step 1: Format Check
log_step "Step 1: Terraform Format Check"
if terraform fmt -check -recursive -diff; then
    log_success "Terraform formatting is correct"
else
    log_warn "Terraform files need formatting. Running terraform fmt..."
    terraform fmt -recursive
    log_success "Formatting applied"
fi

# Step 2: Initialize
log_step "Step 2: Terraform Init"
terraform init \
    -backend=true \
    -input=false \
    -upgrade

log_success "Terraform initialized successfully"

# Step 3: Validate
log_step "Step 3: Terraform Validate"
terraform validate

log_success "Terraform configuration is valid"

# Step 4: Plan
log_step "Step 4: Terraform Plan"
terraform plan \
    -var-file="$TFVARS_FILE" \
    -out="$PLAN_FILE" \
    -input=false \
    -detailed-exitcode || {
        exit_code=$?
        if [[ $exit_code -eq 1 ]]; then
            log_error "Terraform plan failed"
            exit 1
        elif [[ $exit_code -eq 2 ]]; then
            log_info "Infrastructure changes detected"
        fi
    }

log_success "Terraform plan created: $PLAN_FILE"

# Step 5: Apply (unless dry run)
if [[ "$DRY_RUN" == "true" ]]; then
    log_warn "Dry run mode - skipping apply"
    log_info "Review the plan above and run without -d to apply"
    rm -f "$PLAN_FILE"
    exit 0
fi

log_step "Step 5: Terraform Apply"

if [[ "$AUTO_APPROVE" == "true" ]]; then
    log_warn "Auto-approve enabled - applying changes without confirmation"
    terraform apply \
        -input=false \
        "$PLAN_FILE"
else
    echo ""
    read -rp "$(echo -e "${YELLOW}Do you want to apply these changes? (yes/no): ${NC}")" confirm
    if [[ "$confirm" != "yes" ]]; then
        log_warn "Apply cancelled by user"
        rm -f "$PLAN_FILE"
        exit 0
    fi
    terraform apply \
        -input=false \
        "$PLAN_FILE"
fi

# Cleanup plan file
rm -f "$PLAN_FILE"

log_success "Deployment to ${ENVIRONMENT} completed successfully!"

# Step 6: Show key outputs
log_step "Deployment Outputs"
terraform output -no-color

echo ""
log_success "Infrastructure deployment complete!"
echo ""
