#!/bin/bash

# Multi-Tenant SaaS Vending Machine - Delete Local Tenant Script
# This script removes a local tenant from the Kind cluster

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
TENANT_NAME=""
FORCE=false
DRY_RUN=false

# Function to print colored output
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Function to display usage
usage() {
    cat << EOF
Multi-Tenant SaaS Vending Machine - Delete Local Tenant

Usage: $(basename "$0") --name TENANT_NAME [OPTIONS]

Required:
    --name TENANT_NAME    Name of the tenant to delete

Optional:
    --force               Skip confirmation prompt
    --dry-run             Show what would be deleted without actually deleting
    --help                Show this help message

WARNING: This action is IRREVERSIBLE and will delete all tenant data!

Examples:
    $(basename "$0") --name "acmecorp"
    $(basename "$0") --name "waynecorp" --force

EOF
}

# Function to validate tenant exists
validate_tenant_exists() {
    local tenant_db="$PROJECT_ROOT/tenants/${TENANT_NAME}.json"

    if [[ ! -f "$tenant_db" ]]; then
        print_error "Tenant '${TENANT_NAME}' not found"
        print_info "Available tenants:"
        ls -1 "$PROJECT_ROOT/tenants/" 2>/dev/null | grep "\.json$" | sed 's/\.json$//' | sed 's/^/  - /' || echo "  None"
        exit 1
    fi
}

# Function to confirm deletion
confirm_deletion() {
    if [ "$FORCE" = true ]; then
        return 0
    fi

    echo ""
    print_warning "WARNING: You are about to DELETE tenant '${TENANT_NAME}'"
    echo ""
    echo "This will permanently remove:"
    echo "  - All Kubernetes resources in namespace ${TENANT_NAME}"
    echo "  - The namespace itself"
    echo "  - Tenant configuration files"
    echo ""

    read -p "Are you sure you want to proceed? Type the tenant name to confirm: " confirm

    if [[ "$confirm" != "$TENANT_NAME" ]]; then
        print_error "Confirmation failed. Deletion aborted."
        exit 1
    fi

    echo ""
}

# Function to check prerequisites
check_prerequisites() {
    print_info "Checking prerequisites..."

    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl is not installed"
        exit 1
    fi

    # Check cluster connectivity
    if ! kubectl get nodes &> /dev/null; then
        print_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi

    print_success "Prerequisites satisfied"
}

# Function to delete Kubernetes namespace
delete_namespace() {
    print_info "Deleting Kubernetes namespace..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would delete namespace: ${TENANT_NAME}"
        return
    fi

    # Check if namespace exists
    if ! kubectl get namespace "$TENANT_NAME" &>/dev/null; then
        print_warning "Namespace ${TENANT_NAME} does not exist"
        return
    fi

    # Delete namespace (this removes all resources in it)
    kubectl delete namespace "$TENANT_NAME" --wait=false

    # Wait for deletion with timeout
    local timeout=60
    local waited=0
    while kubectl get namespace "$TENANT_NAME" &>/dev/null && [ $waited -lt $timeout ]; do
        sleep 2
        waited=$((waited + 2))
        echo -n "."
    done
    echo ""

    if kubectl get namespace "$TENANT_NAME" &>/dev/null; then
        print_warning "Namespace deletion still in progress (background)"
    else
        print_success "Namespace deleted"
    fi
}

# Function to archive tenant record
archive_tenant_record() {
    print_info "Archiving tenant record..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would archive tenant record"
        return
    fi

    local tenant_file="$PROJECT_ROOT/tenants/${TENANT_NAME}.json"
    local archive_dir="$PROJECT_ROOT/tenants/archive"

    mkdir -p "$archive_dir"
    mv "$tenant_file" "$archive_dir/${TENANT_NAME}-$(date +%Y%m%d-%H%M%S).json"

    print_success "Tenant record archived"
}

# Function to display summary
display_summary() {
    echo ""
    echo "=========================================="
    echo " TENANT DELETION SUMMARY (LOCAL MODE)"
    echo "=========================================="
    echo " Tenant Name: ${TENANT_NAME}"
    echo ""
    echo " Resources Deleted:"
    echo " ✓ Kubernetes namespace and all resources"
    echo " ✓ Tenant record (archived)"
    echo ""
    echo "=========================================="
}

# Main function
main() {
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --name)
                TENANT_NAME="$2"
                shift 2
                ;;
            --force)
                FORCE=true
                shift
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --help)
                usage
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done

    # Validate required arguments
    if [[ -z "$TENANT_NAME" ]]; then
        print_error "Tenant name is required (--name)"
        usage
        exit 1
    fi

    # Display banner
    echo "=========================================="
    echo " SaaS VENDING MACHINE - DELETE TENANT"
    echo "=========================================="
    echo ""

    # Validate tenant exists
    validate_tenant_exists

    # Confirm deletion
    confirm_deletion

    # Check prerequisites
    check_prerequisites

    # Delete namespace
    delete_namespace

    # Archive tenant record
    archive_tenant_record

    # Display summary
    display_summary

    if [ "$DRY_RUN" = true ]; then
        print_warning "DRY RUN completed - no actual changes made"
    else
        print_success "Tenant '${TENANT_NAME}' deleted successfully!"
    fi
}

# Run main function
main "$@"
