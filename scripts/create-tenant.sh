#!/bin/bash

# Multi-Tenant SaaS Vending Machine - Create Tenant Script
# This script creates a fully isolated tenant infrastructure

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
TENANT_TIER="standard"
AWS_REGION="us-east-1"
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
Multi-Tenant SaaS Vending Machine - Create Tenant

Usage: $(basename "$0") --name TENANT_NAME [OPTIONS]

Required:
  --name TENANT_NAME        Name of the tenant (alphanumeric, hyphens allowed)

Optional:
  --environment ENV         Environment (dev|staging|prod) [default: dev]
  --tier TIER              Tenant tier (basic|standard|premium) [default: standard]
  --region REGION          AWS region [default: us-east-1]
  --dry-run                Show what would be created without actually creating
  --help                   Show this help message

Examples:
  $(basename "$0") --name "StarkIndustries"
  $(basename "$0") --name "WayneCorp" --environment prod --tier premium
  $(basename "$0") --name "Oscorp" --dry-run

EOF
}

# Function to validate tenant name
validate_tenant_name() {
    local name="$1"
    
    if [[ -z "$name" ]]; then
        print_error "Tenant name is required"
        exit 1
    fi
    
    # Check length (3-30 characters)
    if [[ ${#name} -lt 3 || ${#name} -gt 30 ]]; then
        print_error "Tenant name must be between 3 and 30 characters"
        exit 1
    fi
    
    # Check format (alphanumeric and hyphens only, must start with letter)
    if ! [[ "$name" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]]; then
        print_error "Tenant name must start with a letter and contain only letters, numbers, and hyphens"
        exit 1
    fi
    
    # Convert to lowercase for consistency
    TENANT_NAME=$(echo "$name" | tr '[:upper:]' '[:lower:]')
}

# Function to check prerequisites
check_prerequisites() {
  print_info "Checking prerequisites..."

  local mode="${RUN_MODE:-aws}"

  # Check Terraform
  if ! command -v terraform &> /dev/null; then
    print_error "Terraform is not installed"
    exit 1
  fi

  # Check kubectl
  if ! command -v kubectl &> /dev/null; then
    print_error "kubectl is not installed"
    exit 1
  fi

  # Check Docker
  if ! command -v docker &> /dev/null; then
    print_error "Docker is not installed"
    exit 1
  fi

  # Check Ansible (optional on Windows)
  if ! command -v ansible &> /dev/null; then
    if [[ "$mode" == "aws" ]] && [[ "$OSTYPE" != "msys" ]] && [[ "$OSTYPE" != "cygwin" ]]; then
      print_error "Ansible is not installed"
      exit 1
    else
      print_warning "Ansible not found - database seeding will be skipped"
    fi
  fi

  # Check AWS CLI (required for AWS mode only)
  if [[ "$mode" == "aws" ]]; then
    if ! command -v aws &> /dev/null; then
      print_error "AWS CLI is not installed"
      exit 1
    fi

    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
      print_error "AWS credentials are not configured or invalid"
      exit 1
    fi
  fi

  print_success "All prerequisites satisfied"
}

# Function to generate unique tenant ID
generate_tenant_id() {
    local timestamp=$(date +%s)
    local random_suffix=$(openssl rand -hex 4 | cut -c1-8)
    echo "${TENANT_NAME}-${timestamp}-${random_suffix}"
}

# Function to create Terraform variables file
create_terraform_vars() {
  local tenant_id="$1"
  local vars_file="$PROJECT_ROOT/terraform/environments/$ENVIRONMENT/terraform-${TENANT_NAME}.tfvars"

  print_info "Creating Terraform variables file..."

  # Pre-compute values based on tenant tier
  local db_class db_storage replicas
  if [[ "$TENANT_TIER" == "premium" ]]; then
    db_class="db.r5.xlarge"
    db_storage=100
    replicas=5
  elif [[ "$TENANT_TIER" == "standard" ]]; then
    db_class="db.t3.medium"
    db_storage=20
    replicas=3
  else
    db_class="db.t3.micro"
    db_storage=20
    replicas=1
  fi

  cat > "$vars_file" << EOF
# Auto-generated Terraform variables for tenant: ${TENANT_NAME}
tenant_name = "${TENANT_NAME}"
tenant_id = "${tenant_id}"
environment = "${ENVIRONMENT}"
tenant_tier = "${TENANT_TIER}"
aws_region = "${AWS_REGION}"

# Tenant-specific configurations
vpc_cidr = "10.${RANDOM}.${RANDOM}.0/24"
s3_bucket_name = "saas-tenant-${TENANT_NAME}-${tenant_id}"

# Database configuration
db_instance_class = "${db_class}"
db_allocated_storage = ${db_storage}

# Kubernetes resources
k8s_namespace = "${TENANT_NAME}"
k8s_replicas = ${replicas}

# Resource tagging
tags = {
  Tenant = "${TENANT_NAME}"
  TenantId = "${tenant_id}"
  Environment = "${ENVIRONMENT}"
  Tier = "${TENANT_TIER}"
  ManagedBy = "vending-machine"
  CreatedAt = "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
}
EOF

  print_success "Terraform variables file created: $vars_file"
  echo "$vars_file"
}

# Function to run Terraform
run_terraform() {
  local vars_file="$1"
  local tf_dir="$PROJECT_ROOT/terraform/environments/$ENVIRONMENT"

  print_info "Running Terraform to create infrastructure..."
  print_info "This will provision actual AWS resources. Please wait..."

  if [ "$DRY_RUN" = true ]; then
    print_warning "DRY RUN MODE - Terraform plan only"
    print_info "Showing what would be created without actually creating..."
    (cd "$tf_dir" && terraform init -backend=false)
    (cd "$tf_dir" && terraform plan -var-file="$vars_file")
    print_warning "DRY RUN complete - no resources were created"
  else
    print_info "Initializing Terraform..."
    (cd "$tf_dir" && terraform init)
    
    print_info "Planning infrastructure changes..."
    (cd "$tf_dir" && terraform plan -var-file="$vars_file")
    
    print_info "Creating AWS infrastructure (this may take 10-15 minutes)..."
    (cd "$tf_dir" && terraform apply -var-file="$vars_file" -auto-approve)

    print_success "Terraform apply completed successfully!"
    
    # Extract outputs from Terraform
    print_info "Extracting Terraform outputs..."
    
    # Get outputs - handle cases where outputs might not exist
    local db_endpoint=""
    local s3_bucket=""
    local iam_role=""
    local vpc_id=""
    local kms_key_arn=""
    
    # Try to get outputs, handle errors gracefully
    db_endpoint=$(cd "$tf_dir" && terraform output -raw "${TENANT_NAME}_db_endpoint" 2>/dev/null || \
      terraform output -raw "database_endpoint" 2>/dev/null || echo "")
    
    s3_bucket=$(cd "$tf_dir" && terraform output -raw "${TENANT_NAME}_s3_bucket" 2>/dev/null || \
      terraform output -raw "s3_bucket_name" 2>/dev/null || echo "")
    
    iam_role=$(cd "$tf_dir" && terraform output -raw "${TENANT_NAME}_iam_role" 2>/dev/null || \
      terraform output -raw "iam_role_arn" 2>/dev/null || echo "")
    
    vpc_id=$(cd "$tf_dir" && terraform output -raw "${TENANT_NAME}_vpc_id" 2>/dev/null || \
      terraform output -raw "vpc_id" 2>/dev/null || echo "")
    
    kms_key_arn=$(cd "$tf_dir" && terraform output -raw "${TENANT_NAME}_kms_key_arn" 2>/dev/null || \
      terraform output -raw "kms_key_arn" 2>/dev/null || echo "")

    print_info "Terraform outputs extracted"
    print_info "Database Endpoint: ${db_endpoint:-'Not available'}"
    print_info "S3 Bucket: ${s3_bucket:-'Not available'}"
    print_info "IAM Role: ${iam_role:-'Not available'}"
    print_info "VPC ID: ${vpc_id:-'Not available'}"

    # Save outputs for Ansible and other scripts
    cat > "/tmp/${TENANT_NAME}-outputs.json" << EOF
{
  "tenant_name": "${TENANT_NAME}",
  "tenant_id": "${tenant_id}",
  "environment": "${ENVIRONMENT}",
  "tier": "${TENANT_TIER}",
  "aws_region": "${AWS_REGION}",
  "database_endpoint": "${db_endpoint}",
  "s3_bucket": "${s3_bucket}",
  "iam_role": "${iam_role}",
  "vpc_id": "${vpc_id}",
  "kms_key_arn": "${kms_key_arn}",
  "created_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
}
EOF
    print_success "Terraform outputs saved to /tmp/${TENANT_NAME}-outputs.json"
  fi
}

# Function to run Ansible playbook for database seeding
run_ansible() {
  print_info "Running Ansible for database seeding..."

  if [ "$DRY_RUN" = true ]; then
    print_warning "DRY RUN MODE - Skipping Ansible execution"
    return
  fi

  # Skip Ansible on Windows (Git Bash/cygwin/msys) as it has compatibility issues
  if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ "$OSTYPE" == "win32" ]]; then
    print_warning "Ansible skipped on Windows (not fully compatible)"
    print_info "Database seeding would normally happen here."
    print_info "For local development, you can manually seed the database if needed."
    return 0
  fi

  local inventory_file="$PROJECT_ROOT/ansible/inventory/hosts"
  local playbook_file="$PROJECT_ROOT/ansible/playbooks/seed-database.yml"

  # Create temporary extra vars file
  local extra_vars_file="/tmp/${TENANT_NAME}-extra-vars.yml"
  cat > "$extra_vars_file" << EOF
---
tenant_name: "${TENANT_NAME}"
tenant_id: "${tenant_id}"
environment: "${ENVIRONMENT}"
tenant_tier: "${TENANT_TIER}"
db_name: "tenant_${TENANT_NAME}_db"
db_user: "tenant_${TENANT_NAME}_user"
db_password: "$(openssl rand -base64 32 | tr -d '=+/')"
EOF

  # Run Ansible playbook with vault password if available
  if [[ -f "$PROJECT_ROOT/ansible/.vault-pass" ]]; then
    ansible-playbook -i "$inventory_file" "$playbook_file" \
      --extra-vars "@$extra_vars_file" \
      --vault-password-file "$PROJECT_ROOT/ansible/.vault-pass"
  else
    ansible-playbook -i "$inventory_file" "$playbook_file" \
      --extra-vars "@$extra_vars_file"
  fi

  print_success "Database seeded successfully"
}

# Function to deploy Kubernetes resources
deploy_kubernetes() {
  print_info "Deploying Kubernetes resources..."

  if [ "$DRY_RUN" = true ]; then
    print_warning "DRY RUN MODE - Kubernetes deployment skipped"
    return
  fi

  local k8s_dir="$PROJECT_ROOT/kubernetes"

  # Export computed values for envsubst
  if [[ "$TENANT_TIER" == "premium" ]]; then
    export ENABLE_CACHING="true"
  else
    export ENABLE_CACHING="false"
  fi

  # Create namespace
  envsubst < "$k8s_dir/base/namespace-template.yml" | kubectl apply -f -

  # Create tenant-specific ConfigMap
  envsubst < "$k8s_dir/tenants/configmap-template.yml" | kubectl apply -f -
    
    # Create tenant-specific Secrets
    envsubst < "$k8s_dir/tenants/secrets-template.yml" | kubectl apply -f -
    
    # Deploy application
    envsubst < "$k8s_dir/tenants/deployment-template.yml" | kubectl apply -f -
    
    # Deploy service
    envsubst < "$k8s_dir/tenants/service-template.yml" | kubectl apply -f -
    
    # Deploy ingress
    envsubst < "$k8s_dir/tenants/ingress-template.yml" | kubectl apply -f -
    
    print_success "Kubernetes resources deployed"
}

# Function to configure S3 bucket
configure_s3() {
    print_info "Configuring S3 bucket for tenant..."
    
    if [ "$DRY_RUN" = true ]; then
        print_warning "DRY RUN MODE - S3 configuration skipped"
        return
    fi
    
    local bucket_name="saas-tenant-${TENANT_NAME}-${tenant_id}"
    
    # Create bucket structure
    aws s3api put-object --bucket "$bucket_name" --key "uploads/" --region "$AWS_REGION" 2>/dev/null || true
    aws s3api put-object --bucket "$bucket_name" --key "exports/" --region "$AWS_REGION" 2>/dev/null || true
    aws s3api put-object --bucket "$bucket_name" --key "backups/" --region "$AWS_REGION" 2>/dev/null || true
    aws s3api put-object --bucket "$bucket_name" --key "logs/" --region "$AWS_REGION" 2>/dev/null || true
    
    print_success "S3 bucket configured"
}

# Function to save tenant information
save_tenant_info() {
    local tenant_id="$1"
    local tenant_db="$PROJECT_ROOT/tenants/${TENANT_NAME}.json"
    
    mkdir -p "$(dirname "$tenant_db")"
    
    cat > "$tenant_db" << EOF
{
  "tenant_name": "${TENANT_NAME}",
  "tenant_id": "${tenant_id}",
  "environment": "${ENVIRONMENT}",
  "tier": "${TENANT_TIER}",
  "aws_region": "${AWS_REGION}",
  "status": "active",
  "created_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "created_by": "$(whoami)",
  "resources": {
    "vpc": "tenant-${TENANT_NAME}-vpc",
    "s3_bucket": "saas-tenant-${TENANT_NAME}-${tenant_id}",
    "namespace": "${TENANT_NAME}",
    "database": "tenant_${TENANT_NAME}_db",
    "iam_role": "tenant-${TENANT_NAME}-role"
  },
  "endpoints": {
    "app_url": "https://${TENANT_NAME}.saas-platform.example.com",
    "api_url": "https://api-${TENANT_NAME}.saas-platform.example.com"
  }
}
EOF

    print_info "Tenant information saved to: $tenant_db"
}

# Function to display summary
display_summary() {
    local tenant_id="$1"
    
    echo ""
    echo "=========================================="
    echo "  TENANT CREATION SUMMARY"
    echo "=========================================="
    echo "  Tenant Name:   ${TENANT_NAME}"
    echo "  Tenant ID:     ${tenant_id}"
    echo "  Environment:   ${ENVIRONMENT}"
    echo "  Tier:          ${TENANT_TIER}"
    echo "  Region:        ${AWS_REGION}"
    echo ""
    echo "  Resources Created:"
    echo "    ✓ VPC with dedicated network"
    echo "    ✓ IAM roles and policies"
    echo "    ✓ S3 bucket for file storage"
    echo "    ✓ Kubernetes namespace"
    echo "    ✓ Database with seeded schema"
    echo "    ✓ Application deployment"
    echo ""
    echo "  Access Information:"
    echo "    App URL:  https://${TENANT_NAME}.saas-platform.example.com"
    echo "    API URL:  https://api-${TENANT_NAME}.saas-platform.example.com"
    echo ""
    echo "=========================================="
}

# Function to rollback on failure
rollback_resources() {
  local tenant_id="$1"
  
  print_warning "Initiating rollback due to failure..."
  
  # Try to destroy Terraform resources if they were created
  local tf_dir="$PROJECT_ROOT/terraform/environments/$ENVIRONMENT"
  local vars_file="$tf_dir/terraform-${TENANT_NAME}.tfvars"
  
  if [[ -f "$vars_file" ]]; then
    print_info "Attempting to destroy Terraform resources..."
    (cd "$tf_dir" && terraform destroy -var-file="$vars_file" -auto-approve) || {
      print_warning "Some Terraform resources may not have been destroyed. Manual cleanup may be required."
    }
    rm -f "$vars_file"
  fi
  
  # Try to delete Kubernetes namespace
  if kubectl get namespace "$TENANT_NAME" &>/dev/null; then
    print_info "Deleting Kubernetes namespace..."
    kubectl delete namespace "$TENANT_NAME" --wait=false 2>/dev/null || true
  fi
  
  # Clean up temp files
  rm -f "/tmp/${TENANT_NAME}-outputs.json"
  rm -f "/tmp/${TENANT_NAME}-extra-vars.yml"
  
  print_info "Rollback completed. Some resources may require manual cleanup."
}

# Main function
main() {
  # Parse command line arguments
  while [[ $# -gt 0 ]]; do
    case $1 in
      --name)
        validate_tenant_name "$2"
        shift 2
        ;;
      --environment)
        ENVIRONMENT="$2"
        shift 2
        ;;
      --tier)
        TENANT_TIER="$2"
        shift 2
        ;;
      --region)
        AWS_REGION="$2"
        shift 2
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
  echo " SaaS VENDING MACHINE"
  echo " Creating Tenant: ${TENANT_NAME}"
  echo "=========================================="
  echo ""

  # Generate tenant ID
  tenant_id=$(generate_tenant_id)
  print_info "Generated Tenant ID: ${tenant_id}"

  # Export tenant_id for envsubst to use in Kubernetes templates
  export TENANT_ID="${tenant_id}"

  # Set trap for cleanup on failure (only if not in dry-run mode)
  if [ "$DRY_RUN" = false ]; then
    trap 'print_error "Script failed!"; rollback_resources "$tenant_id"; exit 1' ERR
  fi

  # Step 1: Check prerequisites
  check_prerequisites

  # Step 2: Create Terraform variables
  local vars_file
  vars_file=$(create_terraform_vars "$tenant_id")

  # Step 3: Run Terraform (creates actual AWS resources)
  run_terraform "$vars_file"

  # Step 4: Run Ansible for database seeding (skip in dry-run)
  if [ "$DRY_RUN" = false ]; then
    run_ansible
  fi

  # Step 5: Deploy to Kubernetes (skip in dry-run)
  if [ "$DRY_RUN" = false ]; then
    deploy_kubernetes
  fi

  # Step 6: Configure S3 (skip in dry-run)
  if [ "$DRY_RUN" = false ]; then
    configure_s3
  fi

  # Step 7: Save tenant information (skip in dry-run)
  if [ "$DRY_RUN" = false ]; then
    save_tenant_info "$tenant_id"
  fi

  # Step 8: Generate architecture visualization
  if [ "$DRY_RUN" = false ]; then
    print_info "Generating architecture visualization..."
    local tenant_info
    tenant_info=$(cat "$PROJECT_ROOT/tenants/${TENANT_NAME}.json" 2>/dev/null) || tenant_info="{}"
    "$SCRIPT_DIR/visualize-architecture.sh" --name "$TENANT_NAME" --environment "$ENVIRONMENT" --format ascii || {
      print_warning "Could not generate architecture visualization"
    }
  fi

  # Remove the error trap after successful completion
  trap - ERR

  # Display summary
  display_summary "$tenant_id"

  if [ "$DRY_RUN" = true ]; then
    print_warning "DRY RUN completed - no actual resources were created"
    print_info "To create the tenant for real, run without --dry-run flag"
  else
    print_success "Tenant creation completed successfully!"
    print_info "Run the following to visualize the architecture:"
    print_info "  ./scripts/visualize-architecture.sh --name ${TENANT_NAME} --format html --output ${TENANT_NAME}-architecture.html"
  fi
}

# Run main function
main "$@"
