#!/bin/bash

# Multi-Tenant SaaS Vending Machine - Create Local Tenant Script
# This script creates a tenant for local Kind development (no AWS resources)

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
Multi-Tenant SaaS Vending Machine - Create Local Tenant

Usage: $(basename "$0") --name TENANT_NAME [OPTIONS]

Required:
    --name TENANT_NAME    Name of the tenant (alphanumeric, hyphens allowed)

Optional:
    --tier TIER           Tenant tier (basic|standard|premium) [default: standard]
    --dry-run             Show what would be created without actually creating
    --help                Show this help message

Examples:
    $(basename "$0") --name "acmecorp"
    $(basename "$0") --name "waynecorp" --tier premium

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

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed"
        exit 1
    fi

    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl is not installed"
        exit 1
    fi

    # Check Kind cluster
    if ! kind get clusters 2>/dev/null | grep -q "saas-local"; then
        print_error "Kind cluster 'saas-local' not found"
        print_info "Run: kind create cluster --name saas-local"
        exit 1
    fi

    # Check cluster connectivity
    if ! kubectl get nodes &> /dev/null; then
        print_error "Cannot connect to Kubernetes cluster"
        print_info "Try: kubectl config use-context kind-saas-local"
        exit 1
    fi

    print_success "All prerequisites satisfied"
}

# Function to generate unique tenant ID
generate_tenant_id() {
    local timestamp=$(date +%s)
    local random_suffix=$(openssl rand -hex 4 | cut -c1-8)
    echo "${TENANT_NAME}-${timestamp}-${random_suffix}"
}

# Function to create Kubernetes namespace
create_namespace() {
    print_info "Creating Kubernetes namespace..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would create namespace: ${TENANT_NAME}"
        return
    fi

    # Check if namespace already exists
    if kubectl get namespace "$TENANT_NAME" &>/dev/null; then
        print_warning "Namespace ${TENANT_NAME} already exists"
        return
    fi

    # Create namespace with labels
    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: ${TENANT_NAME}
  labels:
    tenant: "${TENANT_NAME}"
    tenant-id: "${tenant_id}"
    tier: "${TENANT_TIER}"
    environment: "${ENVIRONMENT}"
    managed-by: "saas-vending-machine"
EOF

    print_success "Namespace ${TENANT_NAME} created"
}

# Function to create resource quota
create_resource_quota() {
    print_info "Creating resource quota..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would create resource quota"
        return
    fi

    # Set resource limits based on tier
    local cpu_limit="2"
    local memory_limit="4Gi"
    local pods_limit="10"

    if [[ "$TENANT_TIER" == "premium" ]]; then
        cpu_limit="8"
        memory_limit="16Gi"
        pods_limit="50"
    elif [[ "$TENANT_TIER" == "standard" ]]; then
        cpu_limit="4"
        memory_limit="8Gi"
        pods_limit="20"
    fi

    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: ${TENANT_NAME}-quota
  namespace: ${TENANT_NAME}
spec:
  hard:
    requests.cpu: "${cpu_limit}"
    requests.memory: ${memory_limit}
    limits.cpu: "${cpu_limit}"
    limits.memory: ${memory_limit}
    pods: "${pods_limit}"
EOF

    print_success "Resource quota created"
}

# Function to create limit range
create_limit_range() {
    print_info "Creating limit range..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would create limit range"
        return
    fi

    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: LimitRange
metadata:
  name: ${TENANT_NAME}-limits
  namespace: ${TENANT_NAME}
spec:
  limits:
  - default:
      cpu: "500m"
      memory: "512Mi"
    defaultRequest:
      cpu: "100m"
      memory: "128Mi"
    max:
      cpu: "2"
      memory: "2Gi"
    min:
      cpu: "50m"
      memory: "64Mi"
    type: Container
EOF

    print_success "Limit range created"
}

# Function to create ConfigMap
create_configmap() {
    print_info "Creating ConfigMap..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would create ConfigMap"
        return
    fi

    local replicas="1"
    if [[ "$TENANT_TIER" == "premium" ]]; then
        replicas="5"
    elif [[ "$TENANT_TIER" == "standard" ]]; then
        replicas="3"
    fi

    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: ${TENANT_NAME}-config
  namespace: ${TENANT_NAME}
data:
  TENANT_NAME: "${TENANT_NAME}"
  TENANT_ID: "${tenant_id}"
  ENVIRONMENT: "${ENVIRONMENT}"
  TIER: "${TENANT_TIER}"
  REPLICAS: "${replicas}"
  DB_HOST: "localhost"
  DB_NAME: "tenant_${TENANT_NAME}_db"
  CACHE_ENABLED: "$([ "$TENANT_TIER" == "premium" ] && echo "true" || echo "false")"
EOF

    print_success "ConfigMap created"
}

# Function to create Secrets
create_secrets() {
    print_info "Creating Secrets..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would create Secrets"
        return
    fi

    # Generate random password
    local db_password=$(openssl rand -base64 32 | tr -d '=+/')

    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: ${TENANT_NAME}-db-credentials
  namespace: ${TENANT_NAME}
type: Opaque
data:
  username: $(echo -n "tenant_${TENANT_NAME}_user" | base64)
  password: $(echo -n "${db_password}" | base64)
  database: $(echo -n "tenant_${TENANT_NAME}_db" | base64)
EOF

    print_success "Secrets created"
}

# Function to create sample deployment
create_deployment() {
    print_info "Creating sample deployment..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would create deployment"
        return
    fi

    local replicas="1"
    if [[ "$TENANT_TIER" == "premium" ]]; then
        replicas="5"
    elif [[ "$TENANT_TIER" == "standard" ]]; then
        replicas="3"
    fi

    cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${TENANT_NAME}-app
  namespace: ${TENANT_NAME}
  labels:
    app: ${TENANT_NAME}
    tenant: ${TENANT_NAME}
spec:
  replicas: ${replicas}
  selector:
    matchLabels:
      app: ${TENANT_NAME}
  template:
    metadata:
      labels:
        app: ${TENANT_NAME}
        tenant: ${TENANT_NAME}
    spec:
      containers:
      - name: app
        image: nginx:alpine
        ports:
        - containerPort: 80
        envFrom:
        - configMapRef:
            name: ${TENANT_NAME}-config
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 500m
            memory: 512Mi
EOF

    print_success "Deployment created"
}

# Function to create service
create_service() {
    print_info "Creating service..."

    if [ "$DRY_RUN" = true ]; then
        print_warning "[DRY RUN] Would create service"
        return
    fi

    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: ${TENANT_NAME}-service
  namespace: ${TENANT_NAME}
spec:
  selector:
    app: ${TENANT_NAME}
  ports:
  - port: 80
    targetPort: 80
  type: ClusterIP
EOF

    print_success "Service created"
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
    "aws_region": "local",
    "status": "active",
    "created_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "created_by": "$(whoami)",
    "resources": {
        "namespace": "${TENANT_NAME}",
        "database": "tenant_${TENANT_NAME}_db",
        "deployment": "${TENANT_NAME}-app",
        "service": "${TENANT_NAME}-service"
    },
    "endpoints": {
        "app_url": "http://${TENANT_NAME}.localhost",
        "api_url": "http://api-${TENANT_NAME}.localhost"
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
    echo " TENANT CREATION SUMMARY (LOCAL MODE)"
    echo "=========================================="
    echo " Tenant Name: ${TENANT_NAME}"
    echo " Tenant ID: ${tenant_id}"
    echo " Environment: ${ENVIRONMENT}"
    echo " Tier: ${TENANT_TIER}"
    echo ""
    echo " Resources Created:"
    echo " ✓ Kubernetes namespace: ${TENANT_NAME}"
    echo " ✓ Resource quota and limits"
    echo " ✓ ConfigMap with tenant configuration"
    echo " ✓ Secrets for database credentials"
    echo " ✓ Sample nginx deployment"
    echo " ✓ Service (ClusterIP)"
    echo ""
    echo " Commands to interact:"
    echo "   kubectl get all -n ${TENANT_NAME}"
    echo "   kubectl logs -n ${TENANT_NAME} -l app=${TENANT_NAME}"
    echo ""
    echo "=========================================="
}

# Function to cleanup on failure
cleanup_on_failure() {
    print_warning "Cleaning up due to failure..."
    kubectl delete namespace "$TENANT_NAME" --wait=false 2>/dev/null || true
    rm -f "$PROJECT_ROOT/tenants/${TENANT_NAME}.json" 2>/dev/null || true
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
            --tier)
                TENANT_TIER="$2"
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

    # Validate tier
    if [[ ! "$TENANT_TIER" =~ ^(basic|standard|premium)$ ]]; then
        print_error "Invalid tier: $TENANT_TIER (must be basic, standard, or premium)"
        exit 1
    fi

    # Display banner
    echo "=========================================="
    echo " SaaS VENDING MACHINE"
    echo " Creating Local Tenant: ${TENANT_NAME}"
    echo "=========================================="
    echo ""

    # Generate tenant ID
    tenant_id=$(generate_tenant_id)
    print_info "Generated Tenant ID: ${tenant_id}"

    # Set trap for cleanup
    if [ "$DRY_RUN" = false ]; then
        trap 'print_error "Script failed!"; cleanup_on_failure; exit 1' ERR
    fi

    # Step 1: Check prerequisites
    check_prerequisites

    # Step 2: Create namespace
    create_namespace

    # Step 3: Create resource quota
    create_resource_quota

    # Step 4: Create limit range
    create_limit_range

    # Step 5: Create ConfigMap
    create_configmap

    # Step 6: Create Secrets
    create_secrets

    # Step 7: Create deployment
    create_deployment

    # Step 8: Create service
    create_service

    # Step 9: Save tenant info (skip in dry-run)
    if [ "$DRY_RUN" = false ]; then
        save_tenant_info "$tenant_id"
    fi

    # Remove error trap
    trap - ERR

    # Display summary
    display_summary "$tenant_id"

    if [ "$DRY_RUN" = true ]; then
        print_warning "DRY RUN completed - no actual resources were created"
        print_info "To create the tenant for real, run without --dry-run flag"
    else
        print_success "Local tenant creation completed successfully!"
        print_info "Check your tenant with: kubectl get all -n ${TENANT_NAME}"
    fi
}

# Run main function
main "$@"
