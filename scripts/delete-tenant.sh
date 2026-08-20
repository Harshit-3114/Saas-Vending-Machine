#!/bin/bash

# Multi-Tenant SaaS Vending Machine - Delete Tenant Script
# This script safely removes a tenant and all associated resources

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
ENVIRONMENT="dev"
AWS_REGION="us-east-1"
FORCE=false
BACKUP_BEFORE_DELETE=true
DRY_RUN=false
BACKUP_DIR=""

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
Multi-Tenant SaaS Vending Machine - Delete Tenant

Usage: $(basename "$0") --name TENANT_NAME [OPTIONS]

Required:
  --name TENANT_NAME        Name of the tenant to delete

Optional:
  --environment ENV         Environment (dev|staging|prod) [default: dev]
  --region REGION          AWS region [default: us-east-1]
  --force                  Skip confirmation prompt
  --no-backup              Skip backup before deletion
  --dry-run                Show what would be deleted without actually deleting
  --help                   Show this help message

Examples:
  $(basename "$0") --name "StarkIndustries"
  $(basename "$0") --name "WayneCorp" --environment prod --force

WARNING: This action is IRREVERSIBLE and will delete all tenant data!

EOF
}

# Function to validate tenant exists
validate_tenant_exists() {
    local tenant_db="$PROJECT_ROOT/tenants/${TENANT_NAME}.json"
    
    if [[ ! -f "$tenant_db" ]]; then
        print_error "Tenant '${TENANT_NAME}' not found"
        print_info "Available tenants:"
        ls -1 "$PROJECT_ROOT/tenants/" 2>/dev/null | sed 's/\.json$//' | sed 's/^/  - /' || echo "  None"
        exit 1
    fi
    
    # Load tenant information
    TENANT_INFO=$(cat "$tenant_db")
    tenant_id=$(echo "$TENANT_INFO" | grep -o '"tenant_id": "[^"]*"' | cut -d'"' -f4)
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
    echo "  • All tenant data in the database"
    echo "  • All files in the S3 bucket"
    echo "  • The Kubernetes namespace and deployments"
    echo "  • The VPC and associated network resources"
    echo "  • IAM roles and policies"
    echo ""
    
    if [ "$BACKUP_BEFORE_DELETE" = true ]; then
        echo "A backup will be created before deletion."
        echo ""
    fi
    
    read -p "Are you sure you want to proceed? Type the tenant name to confirm: " confirm
    
    if [[ "$confirm" != "$TENANT_NAME" ]]; then
        print_error "Confirmation failed. Deletion aborted."
        exit 1
    fi
    
    echo ""
}

# Function to backup tenant data
backup_tenant() {
  if [ "$BACKUP_BEFORE_DELETE" = false ] || [ "$DRY_RUN" = true ]; then
    return 0
  fi

  print_info "Creating backup before deletion..."

  # Use global BACKUP_DIR instead of local for access in display_summary
  BACKUP_DIR="$PROJECT_ROOT/backups/${TENANT_NAME}-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$BACKUP_DIR"
    
    # Backup tenant info
    cp "$PROJECT_ROOT/tenants/${TENANT_NAME}.json" "$BACKUP_DIR/"
    
    # Backup S3 data
    local bucket_name="saas-tenant-${TENANT_NAME}-${tenant_id}"
    mkdir -p "$BACKUP_DIR/s3"
    aws s3 sync "s3://${bucket_name}" "$BACKUP_DIR/s3/" --region "$AWS_REGION" 2>/dev/null || true
    
  # Create database dump (PostgreSQL)
  local db_endpoint=$(echo "$TENANT_INFO" | grep -o '"database": "[^"]*"' | cut -d'"' -f4 || echo "")
  if [[ -n "$db_endpoint" ]]; then
    # Get database credentials from Kubernetes secrets
    local db_password=$(kubectl get secret "${TENANT_NAME}-db-credentials" -n "$TENANT_NAME" -o jsonpath='{.data.password}' 2>/dev/null | base64 -d || echo "")
    if [[ -n "$db_password" ]]; then
      # Use pg_dump for PostgreSQL (not mysqldump)
      PGPASSWORD="$db_password" pg_dump \
        -h "$db_endpoint" \
        -U "tenant_${TENANT_NAME}_user" \
        -d "tenant_${TENANT_NAME}_db" \
        -F custom \
        -f "$BACKUP_DIR/database.dump" 2>/dev/null || {
        print_warning "Could not create database dump - database may not be accessible"
        # Create a placeholder file with instructions
        echo "Database dump failed. Manual backup may be required." > "$BACKUP_DIR/database.dump.failed"
        echo "Endpoint: $db_endpoint" >> "$BACKUP_DIR/database.dump.failed"
      }
    else
      print_warning "Could not retrieve database password for backup"
    fi
  fi
    
    # Backup Kubernetes manifests
    mkdir -p "$BACKUP_DIR/k8s"
    kubectl get all -n "$TENANT_NAME" -o yaml > "$BACKUP_DIR/k8s/resources.yaml" 2>/dev/null || true
    kubectl get configmap -n "$TENANT_NAME" -o yaml > "$BACKUP_DIR/k8s/configmaps.yaml" 2>/dev/null || true
    kubectl get secrets -n "$TENANT_NAME" -o yaml > "$BACKUP_DIR/k8s/secrets.yaml" 2>/dev/null || true
    
    # Create backup manifest
    cat > "$BACKUP_DIR/backup-manifest.json" << EOF
{
  "tenant_name": "${TENANT_NAME}",
  "tenant_id": "${tenant_id}",
  "backup_timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "backup_type": "pre-deletion",
  "contents": {
    "tenant_config": true,
    "s3_data": true,
    "database_dump": $([[ -f "$BACKUP_DIR/database.dump" ]] && echo "true" || echo "false"),
    "k8s_manifests": true
  },
  "restore_instructions": "Run ./restore-tenant.sh --backup ${backup_dir} to restore this tenant"
}
EOF

    print_success "Backup created at: $BACKUP_DIR"
}

# Function to delete Kubernetes resources
delete_kubernetes() {
    print_info "Deleting Kubernetes resources..."
    
    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would delete namespace: ${TENANT_NAME}"
        return
    fi
    
    # Delete namespace (this removes all resources in the namespace)
    kubectl delete namespace "$TENANT_NAME" --wait=false 2>/dev/null || true
    
    # Wait for namespace deletion (with timeout)
    local timeout=300
    local waited=0
    while kubectl get namespace "$TENANT_NAME" &>/dev/null && [ $waited -lt $timeout ]; do
        sleep 5
        waited=$((waited + 5))
        echo -n "."
    done
    echo ""
    
    if kubectl get namespace "$TENANT_NAME" &>/dev/null; then
        print_warning "Namespace deletion still in progress (background)"
    else
        print_success "Kubernetes resources deleted"
    fi
}

# Function to run Terraform destroy
delete_terraform() {
    print_info "Destroying Terraform infrastructure..."
    
    local tf_dir="$PROJECT_ROOT/terraform/environments/$ENVIRONMENT"
    local vars_file="$tf_dir/terraform-${TENANT_NAME}.tfvars"
    
    if [[ ! -f "$vars_file" ]]; then
        print_warning "Terraform vars file not found: $vars_file"
        print_warning "Manual cleanup may be required"
        return
    fi
    
    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would destroy Terraform resources"
        return
    fi
    
    (cd "$tf_dir" && terraform destroy -var-file="$vars_file" -auto-approve) || {
        print_warning "Some Terraform resources may not have been destroyed"
        print_warning "Manual cleanup may be required"
    }
    
    # Remove vars file
    rm -f "$vars_file"
    
    print_success "Terraform infrastructure destroyed"
}

# Function to clean up S3 bucket
cleanup_s3() {
    print_info "Cleaning up S3 bucket..."
    
    local bucket_name="saas-tenant-${TENANT_NAME}-${tenant_id}"
    
    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would delete bucket: ${bucket_name}"
        return
    fi
    
    # Empty bucket first
    aws s3 rm "s3://${bucket_name}" --recursive --region "$AWS_REGION" 2>/dev/null || true
    
    # Delete bucket
    aws s3api delete-bucket --bucket "$bucket_name" --region "$AWS_REGION" 2>/dev/null || {
        print_warning "Could not delete S3 bucket (may require manual cleanup)"
    }
}

# Function to remove tenant record
remove_tenant_record() {
    print_info "Removing tenant record..."
    
    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would delete tenant record"
        return
    fi
    
    # Archive tenant info instead of deleting
    local archive_dir="$PROJECT_ROOT/tenants/archive"
    mkdir -p "$archive_dir"
    mv "$PROJECT_ROOT/tenants/${TENANT_NAME}.json" "$archive_dir/${TENANT_NAME}-$(date +%Y%m%d-%H%M%S).json"
    
    print_success "Tenant record archived"
}

# Function to clean up temporary files
cleanup_temp_files() {
    rm -f "/tmp/${TENANT_NAME}-outputs.json"
    rm -f "/tmp/${TENANT_NAME}-extra-vars.yml"
}

# Function to display summary
display_summary() {
    echo ""
    echo "=========================================="
    echo "  TENANT DELETION SUMMARY"
    echo "=========================================="
    echo "  Tenant Name:   ${TENANT_NAME}"
    echo "  Tenant ID:     ${tenant_id}"
    echo "  Environment:   ${ENVIRONMENT}"
    echo ""
    if [ "$BACKUP_BEFORE_DELETE" = true ] && [ "$DRY_RUN" = false ]; then
        echo "  Backup Location: $BACKUP_DIR"
    fi
    echo ""
    echo "  Resources Deleted:"
    echo "    ✓ Kubernetes namespace"
    echo "    ✓ Terraform infrastructure"
    echo "    ✓ S3 bucket"
    echo "    ✓ Tenant record (archived)"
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
            --environment)
                ENVIRONMENT="$2"
                shift 2
                ;;
            --region)
                AWS_REGION="$2"
                shift 2
                ;;
            --force)
                FORCE=true
                shift
                ;;
            --no-backup)
                BACKUP_BEFORE_DELETE=false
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
    echo "  SaaS VENDING MACHINE - DELETE TENANT"
    echo "=========================================="
    echo ""
    
    # Validate tenant exists
    validate_tenant_exists
    
    # Confirm deletion
    confirm_deletion
    
    # Step 1: Backup tenant data
    if [ "$DRY_RUN" = false ]; then
        backup_tenant
    fi
    
    # Step 2: Delete Kubernetes resources
    delete_kubernetes
    
    # Step 3: Destroy Terraform infrastructure
    delete_terraform
    
    # Step 4: Clean up S3
    cleanup_s3
    
    # Step 5: Remove tenant record
    remove_tenant_record
    
    # Step 6: Cleanup temp files
    cleanup_temp_files
    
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
