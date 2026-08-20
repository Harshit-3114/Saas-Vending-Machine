#!/bin/bash
#
# SaaS Vending Machine - Master Start Script
# This script provides a unified interface to manage the SaaS vending machine platform
#
# Usage: ./start.sh [command] [options]
#

# Only exit on error if not in an interactive terminal (to keep window open for debugging)
if [[ -t 0 ]]; then
    set -e
fi

# Trap errors to show a message before exiting
trap 'echo ""; echo "[ERROR] An error occurred. Script failed."; echo ""; read -p "Press Enter to exit..." 2>/dev/null || true; exit 1' ERR

# Check if running in a proper bash environment
check_bash_environment() {
    # Check if BASH_VERSION is set
    if [[ -z "${BASH_VERSION:-}" ]]; then
        echo "[ERROR] This script must be run with bash."
        echo ""
        echo "On Windows, please use one of the following:"
        echo "  1. Git Bash (right-click and select 'Git Bash Here')"
        echo "  2. Windows Subsystem for Linux (WSL)"
        echo "  3. Run start.bat or start.ps1 instead"
        echo ""
        read -p "Press Enter to exit..." 2>/dev/null || true
        exit 1
    fi

    # Check for Windows-style line endings (CRLF)
    if command -v file &> /dev/null; then
        if file "$0" | grep -q "CRLF"; then
            echo "[WARNING] Script has Windows line endings (CRLF)."
            echo "Converting to Unix line endings..."
            sed -i 's/\r$//' "$0"
            sed -i 's/\r$//' "$SCRIPT_DIR/scripts/"*.sh 2>/dev/null || true
            echo "[INFO] Line endings fixed. Please run the script again."
            exit 0
        fi
    fi
}

# Script directory and project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$SCRIPT_DIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Default values
TENANT_NAME=""
ENVIRONMENT="dev"
TENANT_TIER="standard"
AWS_REGION="us-east-1"
DRY_RUN=false
FORCE=false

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

print_header() {
    echo -e "${CYAN}$1${NC}"
}

# Display banner
display_banner() {
    echo ""
    print_header "╔════════════════════════════════════════════════════════════════╗"
    print_header "║                                                                ║"
    print_header "║          🚀 SaaS VENDING MACHINE PLATFORM 🚀                   ║"
    print_header "║                                                                ║"
    print_header "║     Automated Multi-Tenant Infrastructure Provisioning         ║"
    print_header "║                                                                ║"
    print_header "╚════════════════════════════════════════════════════════════════╝"
    echo ""
}

# Display help
show_help() {
  cat << EOF
SaaS Vending Machine - Master Start Script

Usage: $0 [command] [options]

COMMANDS:
  create, c             Create a new tenant (provisions AWS resources)
  delete, d             Delete an existing tenant
  list, l               List all tenants
  status, s             Show platform status
  visualize, viz        Visualize tenant architecture
  setup-aws             Set up AWS prerequisites (EKS, S3, DynamoDB)
  setup                 Run initial setup/verification
  help, h               Show this help message

CREATE OPTIONS:
  --name NAME           Tenant name (required)
  --environment ENV     Environment (dev|staging|prod) [default: dev]
  --tier TIER           Tenant tier (basic|standard|premium) [default: standard]
  --region REGION       AWS region [default: us-east-1]
  --dry-run             Preview changes without applying

DELETE OPTIONS:
  --name NAME           Tenant name (required)
  --environment ENV     Environment [default: dev]
  --force               Skip confirmation prompt
  --no-backup           Skip backup before deletion
  --dry-run             Preview changes without deleting

LIST OPTIONS:
  --format FORMAT       Output format (table|json|csv) [default: table]
  --environment ENV     Filter by environment
  --status STATUS       Filter by status (active|suspended|archived)
  --details             Show detailed information

VISUALIZE OPTIONS:
  --name NAME           Tenant name (required)
  --format FORMAT       Output format (ascii|html|markdown|mermaid) [default: ascii]
  --output FILE         Output file (optional, prints to stdout if not specified)
  --interactive         Interactive mode with live updates

SETUP-AWS OPTIONS:
  ENV                   Environment to set up (dev|prod) [default: dev]

EXAMPLES:
  # Set up AWS prerequisites (run once per environment)
  $0 setup-aws dev

  # Create a new tenant
  $0 create --name acmecorp --tier standard

  # Create a production tenant
  $0 create --name waynecorp --environment prod --tier premium

  # Dry run
  $0 create --name testcorp --dry-run

  # Visualize tenant architecture
  $0 visualize --name acmecorp --format html --output acmecorp.html

  # List all tenants
  $0 list

  # List with details
  $0 list --details --environment prod

  # Delete a tenant
  $0 delete --name acmecorp --force

  # Check platform status
  $0 status

For more information, see README.md

EOF
}

# Check prerequisites based on mode
check_prerequisites() {
  local mode="${RUN_MODE:-aws}"
  
  print_info "Checking prerequisites for $mode mode..."

  local missing=()

  # Check Terraform (required for both modes)
  if ! command -v terraform &> /dev/null; then
    missing+=("Terraform")
  else
    local tf_version=$(terraform version | head -1)
    print_success "Terraform found: $tf_version"
  fi

  # Check kubectl (required for both modes)
  if ! command -v kubectl &> /dev/null; then
    missing+=("kubectl")
  else
    local k8s_version=$(kubectl version --client 2>/dev/null | head -1 || echo "installed")
    print_success "kubectl found: $k8s_version"
  fi

  # Check Docker (required for both modes)
  if ! command -v docker &> /dev/null; then
    missing+=("Docker")
  else
    local docker_version=$(docker --version)
    print_success "Docker found: $docker_version"
  fi

  # Check Ansible (optional on Windows, required for AWS mode on Linux/Mac)
  if ! command -v ansible &> /dev/null; then
    if [[ "$mode" == "aws" ]] && [[ "$OSTYPE" != "msys" ]] && [[ "$OSTYPE" != "cygwin" ]] && [[ "$OSTYPE" != "win32" ]]; then
      missing+=("Ansible")
    else
      print_warning "Ansible not found - database seeding will be skipped (optional for local mode)"
    fi
  else
    local ansible_version=$(ansible --version | head -1)
    print_success "Ansible found: $ansible_version"
  fi

  # Check openssl (required for both modes)
  if ! command -v openssl &> /dev/null; then
    missing+=("openssl")
  else
    print_success "openssl found"
  fi

  # Check envsubst (required for both modes)
  if ! command -v envsubst &> /dev/null; then
    missing+=("envsubst (gettext)")
  else
    print_success "envsubst found"
  fi

  # Check Kind for local mode
  if [[ "$mode" == "local" ]]; then
    if ! command -v kind &> /dev/null; then
      missing+=("Kind (Kubernetes in Docker)")
    else
      local kind_version=$(kind version | head -1)
      print_success "Kind found: $kind_version"
    fi
  fi

  # Check AWS CLI (only required for AWS mode)
  if [[ "$mode" == "aws" ]]; then
    if ! command -v aws &> /dev/null; then
      missing+=("AWS CLI")
    else
      local aws_version=$(aws --version 2>&1 | head -1)
      print_success "AWS CLI found: $aws_version"
    fi
  fi

  if [ ${#missing[@]} -ne 0 ]; then
    print_error "Missing required tools for $mode mode:"
    for tool in "${missing[@]}"; do
      echo " - $tool"
    done
    echo ""
    print_info "Please install the missing tools and try again."
    echo "See README.md for installation instructions."
    return 1
  fi

  # Check AWS credentials (only for AWS mode)
  if [[ "$mode" == "aws" ]]; then
    print_info "Checking AWS credentials..."
    if ! aws sts get-caller-identity &> /dev/null; then
      print_error "AWS credentials are not configured or invalid"
      print_info "Run 'aws configure' to set up your credentials"
      return 1
    fi

    local aws_identity=$(aws sts get-caller-identity --query 'Arn' --output text)
    print_success "AWS credentials valid: $aws_identity"
  fi

  # Check kubectl configuration
  print_info "Checking kubectl configuration..."
  if ! kubectl get nodes &> /dev/null; then
    print_warning "kubectl is not configured to connect to a cluster"
    if [[ "$mode" == "aws" ]]; then
      print_info "Run 'aws eks update-kubeconfig --region $AWS_REGION --name saas-cluster-$ENVIRONMENT'"
    else
      print_info "Run 'kind create cluster --name saas-local' to create a local cluster"
    fi
  else
    local k8s_cluster=$(kubectl config current-context)
    print_success "kubectl configured: $k8s_cluster"
  fi

  # Check directory structure
  print_info "Checking directory structure..."
  local dirs=("scripts" "terraform" "kubernetes" "ansible" "tenants" "backups")
  for dir in "${dirs[@]}"; do
    if [ -d "$PROJECT_ROOT/$dir" ]; then
      print_success "Directory $dir exists"
    else
      print_warning "Directory $dir missing, creating..."
            mkdir -p "$PROJECT_ROOT/$dir"
        fi
    done
    
    print_success "All prerequisites satisfied!"
    return 0
}

# Show platform status
show_status() {
    display_banner
    print_header "Platform Status"
    echo ""
    
    # Check tools
    print_info "Tools Status:"
    echo "  AWS CLI:        $(command -v aws &> /dev/null && echo -e "${GREEN}✓${NC} $(aws --version 2>&1 | head -1 | cut -d' ' -f1)" || echo -e "${RED}✗ Not installed${NC}")"
    echo "  Terraform:      $(command -v terraform &> /dev/null && echo -e "${GREEN}✓${NC} $(terraform version | head -1 | cut -d' ' -f2)" || echo -e "${RED}✗ Not installed${NC}")"
    echo "  kubectl:        $(command -v kubectl &> /dev/null && echo -e "${GREEN}✓${NC} $(kubectl version --client 2>/dev/null | head -1 | grep -o 'v[0-9.]*' || echo 'installed')" || echo -e "${RED}✗ Not installed${NC}")"
    echo "  Ansible:        $(command -v ansible &> /dev/null && echo -e "${GREEN}✓${NC} $(ansible --version | head -1 | cut -d' ' -f2)" || echo -e "${RED}✗ Not installed${NC}")"
    echo "  Docker:         $(command -v docker &> /dev/null && echo -e "${GREEN}✓${NC} $(docker --version | cut -d' ' -f3 | tr -d ',')" || echo -e "${RED}✗ Not installed${NC}")"
    echo ""
    
    # Check AWS
    print_info "AWS Status:"
    if aws sts get-caller-identity &> /dev/null; then
        local identity=$(aws sts get-caller-identity --output json)
        local account=$(echo "$identity" | grep -o '"Account": "[0-9]*"' | cut -d'"' -f4)
        local user=$(echo "$identity" | grep -o '"Arn": "[^"]*"' | head -1 | cut -d'"' -f4 | cut -d'/' -f2)
        echo -e "  Credentials:    ${GREEN}✓ Valid${NC}"
        echo "  Account:        $account"
        echo "  User:           $user"
        echo "  Region:         ${AWS_REGION}"
    else
        echo -e "  Credentials:    ${RED}✗ Not configured${NC}"
    fi
    echo ""
    
    # Check Kubernetes
    print_info "Kubernetes Status:"
    if kubectl get nodes &> /dev/null; then
        local nodes=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)
        local pods=$(kubectl get pods --all-namespaces --no-headers 2>/dev/null | wc -l)
        local context=$(kubectl config current-context 2>/dev/null || echo "N/A")
        echo -e "  Connection:     ${GREEN}✓ Connected${NC}"
        echo "  Context:        $context"
        echo "  Nodes:          $nodes"
        echo "  Pods:           $pods"
    else
        echo -e "  Connection:     ${YELLOW}⚠ Not connected${NC}"
    fi
    echo ""
    
    # Check tenants
    print_info "Tenant Status:"
    local tenant_count=0
    if [ -d "$PROJECT_ROOT/tenants" ]; then
        tenant_count=$(find "$PROJECT_ROOT/tenants" -name "*.json" -type f 2>/dev/null | wc -l)
    fi
    echo "  Total Tenants:  $tenant_count"
    
    if [ $tenant_count -gt 0 ]; then
        echo ""
        echo "  Recent Tenants:"
        find "$PROJECT_ROOT/tenants" -name "*.json" -type f -exec basename {} .json \; 2>/dev/null | head -5 | while read tenant; do
            echo "    - $tenant"
        done
    fi
    echo ""
}

# Create tenant
run_create() {
    local args=()
    
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --name|--environment|--tier|--region|--dry-run)
                args+=("$1" "$2")
                shift 2
                ;;
            *)
                shift
                ;;
        esac
    done
    
    if [ ${#args[@]} -eq 0 ]; then
        # Interactive mode
        echo ""
        print_header "Create New Tenant"
        echo ""
        
        read -p "Enter tenant name: " TENANT_NAME
        if [ -z "$TENANT_NAME" ]; then
            print_error "Tenant name is required"
            return 1
        fi
        
        echo ""
        echo "Select environment:"
        echo "  1) dev"
        echo "  2) staging"
        echo "  3) prod"
        read -p "Enter choice [1-3, default: 1]: " env_choice
        case $env_choice in
            2) ENVIRONMENT="staging" ;;
            3) ENVIRONMENT="prod" ;;
            *) ENVIRONMENT="dev" ;;
        esac
        
        echo ""
        echo "Select tier:"
        echo "  1) basic"
        echo "  2) standard"
        echo "  3) premium"
        read -p "Enter choice [1-3, default: 2]: " tier_choice
        case $tier_choice in
            1) TENANT_TIER="basic" ;;
            3) TENANT_TIER="premium" ;;
            *) TENANT_TIER="standard" ;;
        esac
        
        args+=("--name" "$TENANT_NAME" "--environment" "$ENVIRONMENT" "--tier" "$TENANT_TIER")
    fi
    
    print_info "Running create-tenant.sh with args: ${args[*]}"
    "$PROJECT_ROOT/scripts/create-tenant.sh" "${args[@]}"
}

# Delete tenant
run_delete() {
    local args=()
    
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --name|--environment|--force|--no-backup|--dry-run)
                if [ "$1" == "--force" ] || [ "$1" == "--no-backup" ] || [ "$1" == "--dry-run" ]; then
                    args+=("$1")
                    shift
                else
                    args+=("$1" "$2")
                    shift 2
                fi
                ;;
            *)
                shift
                ;;
        esac
    done
    
    if [ ${#args[@]} -eq 0 ]; then
        # Interactive mode
        echo ""
        print_header "Delete Tenant"
        echo ""
        
        read -p "Enter tenant name to delete: " TENANT_NAME
        if [ -z "$TENANT_NAME" ]; then
            print_error "Tenant name is required"
            return 1
        fi
        
        args+=("--name" "$TENANT_NAME")
    fi
    
    print_info "Running delete-tenant.sh with args: ${args[*]}"
    "$PROJECT_ROOT/scripts/delete-tenant.sh" "${args[@]}"
}

# List tenants
run_list() {
    local args=()
    
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --format|--environment|--status|--details)
                if [ "$1" == "--details" ]; then
                    args+=("$1")
                    shift
                else
                    args+=("$1" "$2")
                    shift 2
                fi
                ;;
            *)
                shift
                ;;
        esac
    done
    
    "$PROJECT_ROOT/scripts/list-tenants.sh" "${args[@]}"
}

# Main function
main() {
    # Check bash environment first
    check_bash_environment

    # Show banner if no args or first arg is a command
    if [ $# -eq 0 ] || [[ ! "$1" =~ ^- ]]; then
        display_banner
    fi
    
    # Get command
    COMMAND="${1:-help}"
    shift || true
    
  case $COMMAND in
    create|c)
      check_prerequisites
      run_create "$@"
      ;;
    delete|d|remove|rm)
      check_prerequisites
      run_delete "$@"
      ;;
    list|l|ls)
      run_list "$@"
      ;;
    status|s|info)
      show_status
      ;;
    setup|init|check)
      check_prerequisites
      ;;
    visualize|v|viz)
      shift
      "${PROJECT_ROOT}/scripts/visualize-architecture.sh" "$@"
      ;;
    setup-aws|init-aws)
      shift
      "${PROJECT_ROOT}/scripts/setup-aws-prerequisites.sh" "$@"
      ;;
    help|h|--help|-h)
      show_help
      ;;
    *)
      print_error "Unknown command: $COMMAND"
      show_help
      exit 1
      ;;
  esac
}

# Run main function
main "$@"
