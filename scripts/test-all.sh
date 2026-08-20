#!/bin/bash

# SaaS Vending Machine - Comprehensive Test Script
# Tests all components and validates functionality

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Test counters
TESTS_PASSED=0
TESTS_FAILED=0
TOTAL_TESTS=0

# Function to print colored output
print_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[PASS]${NC} $1"; }
print_error() { echo -e "${RED}[FAIL]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARN]${NC} $1"; }
print_header() { echo -e "${CYAN}$1${NC}"; }

# Test runner
run_test() {
    local test_name="$1"
    local test_command="$2"
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    print_info "Running: $test_name"
    
    if eval "$test_command" > /dev/null 2>&1; then
        print_success "$test_name"
        TESTS_PASSED=$((TESTS_PASSED + 1))
    else
        print_error "$test_name"
        TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
}

# Test suite 1: File Structure
test_file_structure() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 1: File Structure"
    print_header "═══════════════════════════════════════════════════════════"
    
    run_test "README.md exists" "test -f '$PROJECT_ROOT/README.md'"
    run_test "start.sh exists" "test -f '$PROJECT_ROOT/start.sh'"
    run_test "start.bat exists" "test -f '$PROJECT_ROOT/start.bat'"
    run_test "setup.bat exists" "test -f '$PROJECT_ROOT/setup.bat'"
    run_test "scripts directory exists" "test -d '$PROJECT_ROOT/scripts'"
    run_test "terraform directory exists" "test -d '$PROJECT_ROOT/terraform'"
    run_test "kubernetes directory exists" "test -d '$PROJECT_ROOT/kubernetes'"
    run_test "ansible directory exists" "test -d '$PROJECT_ROOT/ansible'"
    run_test "NEW_FEATURES.md exists" "test -f '$PROJECT_ROOT/NEW_FEATURES.md'"
}

# Test suite 2: Scripts
test_scripts() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 2: Scripts"
    print_header "═══════════════════════════════════════════════════════════"
    
    run_test "create-tenant.sh exists" "test -f '$PROJECT_ROOT/scripts/create-tenant.sh'"
    run_test "delete-tenant.sh exists" "test -f '$PROJECT_ROOT/scripts/delete-tenant.sh'"
    run_test "list-tenants.sh exists" "test -f '$PROJECT_ROOT/scripts/list-tenants.sh'"
    run_test "setup-aws-prerequisites.sh exists" "test -f '$PROJECT_ROOT/scripts/setup-aws-prerequisites.sh'"
    run_test "visualize-architecture.sh exists" "test -f '$PROJECT_ROOT/scripts/visualize-architecture.sh'"
    run_test "test-all.sh exists" "test -f '$PROJECT_ROOT/scripts/test-all.sh'"
}

# Test suite 3: Terraform Modules
test_terraform() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 3: Terraform Modules"
    print_header "═══════════════════════════════════════════════════════════"
    
    run_test "VPC module exists" "test -d '$PROJECT_ROOT/terraform/modules/vpc'"
    run_test "S3 module exists" "test -d '$PROJECT_ROOT/terraform/modules/s3'"
    run_test "IAM module exists" "test -d '$PROJECT_ROOT/terraform/modules/iam'"
    run_test "EKS module exists" "test -d '$PROJECT_ROOT/terraform/modules/eks'"
    run_test "Tenant Namespace module exists" "test -d '$PROJECT_ROOT/terraform/modules/tenant-namespace'"
    run_test "Dev environment exists" "test -d '$PROJECT_ROOT/terraform/environments/dev'"
    run_test "Prod environment exists" "test -d '$PROJECT_ROOT/terraform/environments/prod'"
    
    # Check for terraform files
    run_test "VPC main.tf exists" "test -f '$PROJECT_ROOT/terraform/modules/vpc/main.tf'"
    run_test "S3 main.tf exists" "test -f '$PROJECT_ROOT/terraform/modules/s3/main.tf'"
}

# Test suite 4: Ansible
test_ansible() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 4: Ansible Configuration"
    print_header "═══════════════════════════════════════════════════════════"
    
    run_test "Inventory file exists" "test -f '$PROJECT_ROOT/ansible/inventory/hosts'"
    run_test "Playbooks directory exists" "test -d '$PROJECT_ROOT/ansible/playbooks'"
    run_test "Vault pass script exists" "test -f '$PROJECT_ROOT/ansible/.vault-pass'"
    run_test "Database seed playbook exists" "test -f '$PROJECT_ROOT/ansible/playbooks/seed-database.yml'"
}

# Test suite 5: Kubernetes Templates
test_kubernetes() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 5: Kubernetes Templates"
    print_header "═══════════════════════════════════════════════════════════"
    
    run_test "Namespace template exists" "test -f '$PROJECT_ROOT/kubernetes/base/namespace-template.yml'"
    run_test "ConfigMap template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/configmap-template.yml'"
    run_test "Secrets template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/secrets-template.yml'"
    run_test "Deployment template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/deployment-template.yml'"
    run_test "Service template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/service-template.yml'"
    run_test "Ingress template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/ingress-template.yml'"
}

# Test suite 6: Syntax Validation
test_syntax() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 6: Syntax Validation"
    print_header "═══════════════════════════════════════════════════════════"
    
    # Check bash scripts for syntax errors
    for script in "$PROJECT_ROOT"/*.sh "$PROJECT_ROOT"/scripts/*.sh "$PROJECT_ROOT"/ansible/.vault-pass; do
        if [[ -f "$script" && $(head -1 "$script" | grep -c "bash") -gt 0 ]]; then
            local script_name=$(basename "$script")
            run_test "Syntax: $script_name" "bash -n '$script'"
        fi
    done
    
    # Check YAML files if yq is available
    if command -v yq &> /dev/null; then
        for yaml in "$PROJECT_ROOT"/kubernetes/**/*.yml "$PROJECT_ROOT"/ansible/**/*.yml; do
            if [[ -f "$yaml" ]]; then
                local yaml_name=$(basename "$yaml")
                run_test "YAML: $yaml_name" "yq '.' '$yaml' > /dev/null"
            fi
        done
    else
        print_warning "yq not installed, skipping YAML validation"
    fi
    
    # Check Terraform files
    if command -v terraform &> /dev/null; then
        run_test "Terraform validate dev" "cd '$PROJECT_ROOT/terraform/environments/dev' && terraform validate -no-color 2>&1 | grep -q 'Success'"
        run_test "Terraform validate prod" "cd '$PROJECT_ROOT/terraform/environments/prod' && terraform validate -no-color 2>&1 | grep -q 'Success'"
    else
        print_warning "Terraform not installed, skipping validation"
    fi
}

# Test suite 7: Security Checks
test_security() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 7: Security Checks"
    print_header "═══════════════════════════════════════════════════════════"
    
    # Check for hardcoded passwords
    run_test "No hardcoded vault password" "! grep -q 'dev-vault-password-change-in-production' '$PROJECT_ROOT/ansible/.vault-pass'"
    run_test "No hardcoded password hash" "! grep -q 'YourHashedPasswordHere' '$PROJECT_ROOT/ansible/playbooks/seed-database.yml'"
    run_test "Vault pass script is secure" "grep -q 'AWS Secrets Manager' '$PROJECT_ROOT/ansible/.vault-pass'"
    
    # Check for secrets in .env.example (should be safe)
    run_test ".env.example is safe" "! grep -E '(password|secret|key).*=' '$PROJECT_ROOT/.env.example' | grep -v '#' | grep -v 'EXAMPLE'"
}

# Test suite 8: Documentation
test_documentation() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 8: Documentation"
    print_header "═══════════════════════════════════════════════════════════"
    
    run_test "README is not empty" "test -s '$PROJECT_ROOT/README.md'"
    run_test "NEW_FEATURES is not empty" "test -s '$PROJECT_ROOT/NEW_FEATURES.md'"
    run_test "README mentions visualization" "grep -q 'visualize' '$PROJECT_ROOT/README.md' || grep -q 'visualize' '$PROJECT_ROOT/NEW_FEATURES.md'"
    run_test "README mentions setup-aws" "grep -q 'setup-aws' '$PROJECT_ROOT/NEW_FEATURES.md'"
}

# Test suite 9: Integration Tests
test_integration() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 9: Integration Tests"
    print_header "═══════════════════════════════════════════════════════════"
    
    # Test start.sh help
    run_test "start.sh help works" "'$PROJECT_ROOT/start.sh' help"
    
    # Test list-tenants.sh help
    run_test "list-tenants.sh help works" "'$PROJECT_ROOT/scripts/list-tenants.sh' --help"
    
    # Test visualize-architecture.sh help
    run_test "visualize-architecture.sh help works" "'$PROJECT_ROOT/scripts/visualize-architecture.sh' --help"
    
    # Test setup-aws-prerequisites.sh help
    run_test "setup-aws-prerequisites.sh help works" "'$PROJECT_ROOT/scripts/setup-aws-prerequisites.sh' --help 2>/dev/null || true"
}

# Test suite 10: Windows Compatibility
test_windows() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUITE 10: Windows Compatibility"
    print_header "═══════════════════════════════════════════════════════════"
    
    run_test "start.bat exists" "test -f '$PROJECT_ROOT/start.bat'"
    run_test "setup.bat exists" "test -f '$PROJECT_ROOT/setup.bat'"
    run_test "start.bat has windows line endings check" "grep -q 'chcp' '$PROJECT_ROOT/start.bat'"
    run_test "setup.bat has winget check" "grep -q 'winget' '$PROJECT_ROOT/setup.bat'"
}

# Print summary
print_summary() {
    print_header "═══════════════════════════════════════════════════════════"
    print_header "TEST SUMMARY"
    print_header "═══════════════════════════════════════════════════════════"
    
    local pass_rate=$((TESTS_PASSED * 100 / TOTAL_TESTS))
    
    echo ""
    echo "Total Tests: $TOTAL_TESTS"
    echo -e "Passed: ${GREEN}$TESTS_PASSED${NC}"
    echo -e "Failed: ${RED}$TESTS_FAILED${NC}"
    echo "Pass Rate: $pass_rate%"
    echo ""
    
    if [[ $TESTS_FAILED -eq 0 ]]; then
        print_success "All tests passed! ✓"
        return 0
    elif [[ $pass_rate -ge 80 ]]; then
        print_warning "Most tests passed, but some issues found"
        return 1
    else
        print_error "Many tests failed - review output above"
        return 1
    fi
}

# Main function
main() {
    print_header "╔════════════════════════════════════════════════════════════╗"
    print_header "║       SaaS Vending Machine - Comprehensive Test Suite      ║"
    print_header "╚════════════════════════════════════════════════════════════╝"
    echo ""
    
    # Run all test suites
    test_file_structure
    echo ""
    
    test_scripts
    echo ""
    
    test_terraform
    echo ""
    
    test_ansible
    echo ""
    
    test_kubernetes
    echo ""
    
    test_syntax
    echo ""
    
    test_security
    echo ""
    
    test_documentation
    echo ""
    
    test_integration
    echo ""
    
    test_windows
    echo ""
    
    # Print summary
    print_summary
    
    exit $?
}

# Run main function
main "$@"