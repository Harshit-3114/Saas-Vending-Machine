#!/bin/bash

# Comprehensive Test Suite for SaaS Vending Machine
# Tests all components, modes, and features

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Counters
TESTS_PASSED=0
TESTS_FAILED=0
TEST_COUNT=0

# Arrays to track results
PASS_TESTS=()
FAIL_TESTS=()

print_header() { echo -e "${CYAN}$1${NC}"; }
print_success() { echo -e "${GREEN}✓ $1${NC}"; }
print_error() { echo -e "${RED}✗ $1${NC}"; }
print_warning() { echo -e "${YELLOW}⚠ $1${NC}"; }
print_info() { echo -e "${BLUE}ℹ $1${NC}"; }

run_test() {
    local test_name="$1"
    local test_cmd="$2"
    local expected="${3:-0}"
    
    TEST_COUNT=$((TEST_COUNT + 1))
    echo -n "  Test $TEST_COUNT: $test_name... "
    
    if eval "$test_cmd" > /dev/null 2>&1; then
        local result=0
    else
        local result=1
    fi
    
    if [[ "$result" == "$expected" ]]; then
        print_success "PASS"
        TESTS_PASSED=$((TESTS_PASSED + 1))
        PASS_TESTS+=("$test_name")
        return 0
    else
        print_error "FAIL"
        TESTS_FAILED=$((TESTS_FAILED + 1))
        FAIL_TESTS+=("$test_name")
        return 1
    fi
}

print_section() {
    echo ""
    print_header "═══════════════════════════════════════════════════════════════"
    print_header "  $1"
    print_header "═══════════════════════════════════════════════════════════════"
    echo ""
}

# ============================================
# TEST SUITE 1: FILE STRUCTURE
# ============================================
test_file_structure() {
    print_section "TEST SUITE 1: FILE STRUCTURE"
    
    run_test "README.md exists" "test -f '$PROJECT_ROOT/README.md'"
    run_test "start.sh exists" "test -f '$PROJECT_ROOT/start.sh'"
    run_test "start.bat exists" "test -f '$PROJECT_ROOT/start.bat'"
    run_test "setup.bat exists" "test -f '$PROJECT_ROOT/setup.bat'"
    run_test "NEW_FEATURES.md exists" "test -f '$PROJECT_ROOT/NEW_FEATURES.md'"
    run_test ".env.example exists" "test -f '$PROJECT_ROOT/.env.example'"
    run_test ".gitignore exists" "test -f '$PROJECT_ROOT/.gitignore'"
}

# ============================================
# TEST SUITE 2: SCRIPT FILES
# ============================================
test_scripts() {
    print_section "TEST SUITE 2: SCRIPT FILES"
    
    run_test "create-tenant.sh exists" "test -f '$PROJECT_ROOT/scripts/create-tenant.sh'"
    run_test "delete-tenant.sh exists" "test -f '$PROJECT_ROOT/scripts/delete-tenant.sh'"
    run_test "list-tenants.sh exists" "test -f '$PROJECT_ROOT/scripts/list-tenants.sh'"
    run_test "setup-aws-prerequisites.sh exists" "test -f '$PROJECT_ROOT/scripts/setup-aws-prerequisites.sh'"
    run_test "visualize-architecture.sh exists" "test -f '$PROJECT_ROOT/scripts/visualize-architecture.sh'"
    run_test "test-suite.sh exists" "test -f '$PROJECT_ROOT/scripts/test-suite.sh'"
    
    # Check scripts are executable (or at least have shebang)
    for script in "$PROJECT_ROOT/scripts/"*.sh; do
        if [[ -f "$script" ]]; then
            local name=$(basename "$script")
            run_test "Script has shebang: $name" "head -1 '$script' | grep -q '#!/bin/bash'"
        fi
    done
}

# ============================================
# TEST SUITE 3: TERRAFORM MODULES
# ============================================
test_terraform() {
    print_section "TEST SUITE 3: TERRAFORM MODULES"
    
    run_test "VPC module directory exists" "test -d '$PROJECT_ROOT/terraform/modules/vpc'"
    run_test "S3 module directory exists" "test -d '$PROJECT_ROOT/terraform/modules/s3'"
    run_test "IAM module directory exists" "test -d '$PROJECT_ROOT/terraform/modules/iam'"
    run_test "EKS module directory exists" "test -d '$PROJECT_ROOT/terraform/modules/eks'"
    run_test "Tenant-namespace module exists" "test -d '$PROJECT_ROOT/terraform/modules/tenant-namespace'"
    
    run_test "Dev environment exists" "test -d '$PROJECT_ROOT/terraform/environments/dev'"
    run_test "Prod environment exists" "test -d '$PROJECT_ROOT/terraform/environments/prod'"
    
    run_test "VPC main.tf exists" "test -f '$PROJECT_ROOT/terraform/modules/vpc/main.tf'"
    run_test "S3 main.tf exists" "test -f '$PROJECT_ROOT/terraform/modules/s3/main.tf'"
    run_test "IAM main.tf exists" "test -f '$PROJECT_ROOT/terraform/modules/iam/main.tf'"
    run_test "EKS main.tf exists" "test -f '$PROJECT_ROOT/terraform/modules/eks/main.tf'"
    run_test "Dev main.tf exists" "test -f '$PROJECT_ROOT/terraform/environments/dev/main.tf'"
}

# ============================================
# TEST SUITE 4: ANSIBLE CONFIGURATION
# ============================================
test_ansible() {
    print_section "TEST SUITE 4: ANSIBLE CONFIGURATION"
    
    run_test "Inventory file exists" "test -f '$PROJECT_ROOT/ansible/inventory/hosts'"
    run_test "Vault pass script exists" "test -f '$PROJECT_ROOT/ansible/.vault-pass'"
    run_test "Seed database playbook exists" "test -f '$PROJECT_ROOT/ansible/playbooks/seed-database.yml'"
    run_test "Database role exists" "test -d '$PROJECT_ROOT/ansible/roles/database'"
    
    # Security tests
    run_test "No hardcoded vault password" "! grep -q 'dev-vault-password-change-in-production' '$PROJECT_ROOT/ansible/.vault-pass'"
    run_test "No hardcoded password hash" "! grep -q 'YourHashedPasswordHere' '$PROJECT_ROOT/ansible/playbooks/seed-database.yml'"
    run_test "Vault pass uses AWS Secrets Manager" "grep -q 'AWS Secrets Manager' '$PROJECT_ROOT/ansible/.vault-pass'"
}

# ============================================
# TEST SUITE 5: KUBERNETES TEMPLATES
# ============================================
test_kubernetes() {
    print_section "TEST SUITE 5: KUBERNETES TEMPLATES"
    
    run_test "Namespace template exists" "test -f '$PROJECT_ROOT/kubernetes/base/namespace-template.yml'"
    run_test "ConfigMap template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/configmap-template.yml'"
    run_test "Secrets template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/secrets-template.yml'"
    run_test "Deployment template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/deployment-template.yml'"
    run_test "Service template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/service-template.yml'"
    run_test "Ingress template exists" "test -f '$PROJECT_ROOT/kubernetes/tenants/ingress-template.yml'"
}

# ============================================
# TEST SUITE 6: SYNTAX VALIDATION
# ============================================
test_syntax() {
    print_section "TEST SUITE 6: SYNTAX VALIDATION"
    
    # Bash syntax
    for script in "$PROJECT_ROOT/start.sh" "$PROJECT_ROOT/scripts/"*.sh "$PROJECT_ROOT/ansible/.vault-pass"; do
        if [[ -f "$script" ]]; then
            local name=$(basename "$script")
            run_test "Bash syntax: $name" "bash -n '$script'"
        fi
    done
    
    # YAML syntax (basic check)
    for yaml in "$PROJECT_ROOT/kubernetes/base/"*.yml "$PROJECT_ROOT/kubernetes/tenants/"*.yml; do
        if [[ -f "$yaml" ]]; then
            local name=$(basename "$yaml")
            run_test "YAML check: $name" "grep -q 'apiVersion:' '$yaml'"
        fi
    done
}

# ============================================
# TEST SUITE 7: SECURITY CHECKS
# ============================================
test_security() {
    print_section "TEST SUITE 7: SECURITY CHECKS"
    
    run_test "No hardcoded secrets in .env.example" "! grep -E 'password|secret|key.*=' '$PROJECT_ROOT/.env.example' | grep -v '#' | grep -v 'EXAMPLE' | grep -v 'change'"
    run_test ".gitignore includes .env" "grep -q '.env' '$PROJECT_ROOT/.gitignore'"
    run_test ".gitignore includes tfstate" "grep -q 'tfstate' '$PROJECT_ROOT/.gitignore'"
    run_test "SSH key path is configurable" "grep -q 'ANSIBLE_SSH_KEY_PATH' '$PROJECT_ROOT/ansible/inventory/hosts'"
    run_test "Bastion host is configurable" "grep -q 'ANSIBLE_BASTION_HOST' '$PROJECT_ROOT/ansible/inventory/hosts'"
}

# ============================================
# TEST SUITE 8: START.BAT INTEGRATION
# ============================================
test_start_bat() {
    print_section "TEST SUITE 8: START.BAT INTEGRATION"
    
    run_test "start.bat has mode selection" "grep -q 'mode_selection' '$PROJECT_ROOT/start.bat'"
    run_test "Local mode option exists" "grep -q 'LOCAL RESOURCES' '$PROJECT_ROOT/start.bat'"
    run_test "AWS mode option exists" "grep -q 'AWS RESOURCES' '$PROJECT_ROOT/start.bat'"
    run_test "Local menu exists" "grep -q 'local_menu' '$PROJECT_ROOT/start.bat'"
    run_test "AWS menu exists" "grep -q 'aws_menu' '$PROJECT_ROOT/start.bat'"
    run_test "AWS setup flow exists" "grep -q 'setup_aws_mode' '$PROJECT_ROOT/start.bat'"
    run_test "Kind installation in local mode" "grep -q 'InstallKind' '$PROJECT_ROOT/start.bat'"
    run_test "AWS credential validation" "grep -q 'aws sts get-caller-identity' '$PROJECT_ROOT/start.bat'"
    run_test "Visualization in AWS menu" "grep -q 'aws_visualize' '$PROJECT_ROOT/start.bat'"
    run_test "Mode switching available" "grep -q 'Switch to Local Mode' '$PROJECT_ROOT/start.bat'"
    run_test "Mode switching available" "grep -q 'Switch to AWS Mode' '$PROJECT_ROOT/start.bat'"
}

# ============================================
# TEST SUITE 9: FUNCTIONAL TESTS
# ============================================
test_functional() {
    print_section "TEST SUITE 9: FUNCTIONAL TESTS"
    
    # Test help commands work
    run_test "start.sh help works" "'$PROJECT_ROOT/start.sh' help"
    run_test "list-tenants.sh help works" "'$PROJECT_ROOT/scripts/list-tenants.sh' --help"
    run_test "visualize-architecture.sh help works" "'$PROJECT_ROOT/scripts/visualize-architecture.sh' --help"
    
    # Test directory creation
    run_test "Tenants directory exists" "test -d '$PROJECT_ROOT/tenants'"
    run_test "Backups directory exists" "test -d '$PROJECT_ROOT/backups'"
}

# ============================================
# TEST SUITE 10: START.SH MODE SUPPORT
# ============================================
test_start_sh_modes() {
    print_section "TEST SUITE 10: START.SH MODE SUPPORT"
    
    run_test "start.sh references RUN_MODE" "grep -q 'RUN_MODE' '$PROJECT_ROOT/start.sh'"
    run_test "start.sh has local mode check" "grep -q 'local' '$PROJECT_ROOT/start.sh'"
    run_test "start.sh has aws mode check" "grep -q 'aws' '$PROJECT_ROOT/start.sh'"
}

# ============================================
# MAIN EXECUTION
# ============================================
main() {
    print_header "╔════════════════════════════════════════════════════════════════╗"
    print_header "║     SaaS VENDING MACHINE - COMPREHENSIVE TEST SUITE          ║"
    print_header "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    print_info "Testing all components, modes, and features..."
    echo ""
    
    # Run all test suites
    test_file_structure
    test_scripts
    test_terraform
    test_ansible
    test_kubernetes
    test_syntax
    test_security
    test_start_bat
    test_functional
    test_start_sh_modes
    
    # Print summary
    echo ""
    print_header "══════════════════════════════════════════════════════════════════"
    print_header "                        TEST SUMMARY                              "
    print_header "══════════════════════════════════════════════════════════════════"
    echo ""
    
    local pass_rate=0
    if [[ $TEST_COUNT -gt 0 ]]; then
        pass_rate=$((TESTS_PASSED * 100 / TEST_COUNT))
    fi
    
    echo "  Total Tests:    $TEST_COUNT"
    echo -e "  Passed:         ${GREEN}$TESTS_PASSED${NC}"
    echo -e "  Failed:         ${RED}$TESTS_FAILED${NC}"
    echo "  Pass Rate:      $pass_rate%"
    
    if [[ $TESTS_FAILED -gt 0 ]]; then
        echo ""
        print_error "Failed Tests:"
        for test in "${FAIL_TESTS[@]}"; do
            echo "    - $test"
        done
    fi
    
    echo ""
    
    if [[ $TESTS_FAILED -eq 0 ]]; then
        print_header "╔════════════════════════════════════════════════════════════════╗"
        print_header "║              🎉 ALL TESTS PASSED! ✅ 🎉                       ║"
        print_header "╚════════════════════════════════════════════════════════════════╝"
        echo ""
        print_success "The SaaS Vending Machine is ready to use!"
        print_info "Next steps:"
        echo "  Windows: Double-click start.bat"
        echo "  Linux/Mac: ./start.sh"
        echo ""
        return 0
    elif [[ $pass_rate -ge 80 ]]; then
        print_warning "Most tests passed, but some issues were found."
        print_info "Review the failed tests above and fix any critical issues."
        return 1
    else
        print_error "Many tests failed - please review the output above."
        return 1
    fi
}

# Run main function
main "$@"