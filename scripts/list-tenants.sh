#!/bin/bash

# Multi-Tenant SaaS Vending Machine - List Tenants Script
# This script displays information about all tenants

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Output format
FORMAT="table"
FILTER_ENVIRONMENT=""
FILTER_STATUS=""
SHOW_DETAILS=false

# Function to print colored output
print_info() {
    echo -e "${BLUE}$1${NC}"
}

print_success() {
    echo -e "${GREEN}$1${NC}"
}

print_error() {
    echo -e "${RED}$1${NC}"
}

print_warning() {
    echo -e "${YELLOW}$1${NC}"
}

print_header() {
    echo -e "${CYAN}$1${NC}"
}

# Function to display usage
usage() {
    cat << EOF
Multi-Tenant SaaS Vending Machine - List Tenants

Usage: $(basename "$0") [OPTIONS]

Options:
  --format FORMAT          Output format (table|json|csv) [default: table]
  --environment ENV        Filter by environment (dev|staging|prod)
  --status STATUS          Filter by status (active|suspended|archived)
  --details                Show detailed information for each tenant
  --help                   Show this help message

Examples:
  $(basename "$0")
  $(basename "$0") --format json
  $(basename "$0") --environment prod
  $(basename "$0") --status active --details
  $(basename "$0") --format csv --environment dev

EOF
}

# Function to get tenant files
get_tenant_files() {
    local tenants_dir="$PROJECT_ROOT/tenants"
    
    if [[ ! -d "$tenants_dir" ]]; then
        return
    fi
    
    find "$tenants_dir" -maxdepth 1 -name "*.json" -type f 2>/dev/null
}

# Function to get archived tenant files
get_archived_tenant_files() {
    local archive_dir="$PROJECT_ROOT/tenants/archive"
    
    if [[ ! -d "$archive_dir" ]]; then
        return
    fi
    
    find "$archive_dir" -maxdepth 1 -name "*.json" -type f 2>/dev/null
}

# Function to extract tenant info from JSON
extract_tenant_info() {
    local file="$1"
    local field="$2"
    
    # Use grep for simple extraction (works without jq)
    grep -o "\"$field\": \"[^\"]*\"" "$file" 2>/dev/null | cut -d'"' -f4 || echo "N/A"
}

# Function to get resource status from AWS
get_resource_status() {
    local tenant_name="$1"
    local environment="$2"
    
    local status="unknown"
    
    # Check Kubernetes namespace
    if kubectl get namespace "$tenant_name" &>/dev/null; then
        status="running"
    else
        status="stopped"
    fi
    
    echo "$status"
}

# Function to format date
format_date() {
    local date_str="$1"
    
    if [[ "$date_str" == "N/A" || -z "$date_str" ]]; then
        echo "N/A"
        return
    fi
    
    # Convert to more readable format
    date -d "$date_str" +"%Y-%m-%d %H:%M" 2>/dev/null || echo "$date_str"
}

# Function to format table output
format_table() {
    local files="$1"
    
    if [[ -z "$files" ]]; then
        print_info "No tenants found."
        return
    fi
    
    # Print table header
    printf "\n"
    print_header "$(printf '╔%-15s╦%-12s╦%-10s╦%-12s╦%-20s╦%-15s╗\n' '════════════════' '════════════' '══════════' '════════════' '════════════════════' '═══════════════')"
    print_header "$(printf '║ %-14s ║ %-10s ║ %-8s ║ %-10s ║ %-18s ║ %-13s ║\n' 'TENANT NAME' 'ENVIRONMENT' 'TIER' 'STATUS' 'CREATED' 'REAL-TIME')"
    print_header "$(printf '╠%-15s╬%-12s╬%-10s╬%-12s╬%-20s╬%-15s╣\n' '════════════════' '════════════' '══════════' '════════════' '════════════════════' '═══════════════')"
    
    # Print table rows
    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            local name=$(extract_tenant_info "$file" "tenant_name")
            local env=$(extract_tenant_info "$file" "environment")
            local tier=$(extract_tenant_info "$file" "tier")
            local status=$(extract_tenant_info "$file" "status")
            local created=$(extract_tenant_info "$file" "created_at")
            
            # Apply filters
            if [[ -n "$FILTER_ENVIRONMENT" && "$env" != "$FILTER_ENVIRONMENT" ]]; then
                continue
            fi
            if [[ -n "$FILTER_STATUS" && "$status" != "$FILTER_STATUS" ]]; then
                continue
            fi
            
            # Get real-time status
            local rt_status=$(get_resource_status "$name" "$env")
            
            # Format created date
            local created_formatted=$(format_date "$created")
            
            printf "║ %-14s ║ %-10s ║ %-8s ║ %-10s ║ %-18s ║ %-13s ║\n" \
                "$name" "$env" "$tier" "$status" "$created_formatted" "$rt_status"
        fi
    done <<< "$files"
    
    print_header "$(printf '╚%-15s╩%-12s╩%-10s╩%-12s╩%-20s╩%-15s╝\n' '════════════════' '════════════' '══════════' '════════════' '════════════════════' '═══════════════')"
    printf "\n"
}

# Function to format JSON output
format_json() {
    local files="$1"
    
    if [[ -z "$files" ]]; then
        echo "[]"
        return
    fi
    
    echo "["
    local first=true
    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            local name=$(extract_tenant_info "$file" "tenant_name")
            local env=$(extract_tenant_info "$file" "environment")
            
            # Apply filters
            if [[ -n "$FILTER_ENVIRONMENT" && "$env" != "$FILTER_ENVIRONMENT" ]]; then
                continue
            fi
            
            if [[ "$first" == "false" ]]; then
                echo ","
            fi
            first=false
            
            # Read full JSON and add real-time status
            local json=$(cat "$file")
            local rt_status=$(get_resource_status "$name" "$env")
            
            # Add real-time status to JSON
            echo "$json" | sed "s/}$/, \"real_time_status\": \"$rt_status\" }/"
        fi
    done <<< "$files"
    echo ""
    echo "]"
}

# Function to format CSV output
format_csv() {
    local files="$1"
    
    # Print CSV header
    echo "tenant_name,environment,tier,status,created_at,real_time_status"
    
    if [[ -z "$files" ]]; then
        return
    fi
    
    # Print CSV rows
    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            local name=$(extract_tenant_info "$file" "tenant_name")
            local env=$(extract_tenant_info "$file" "environment")
            local tier=$(extract_tenant_info "$file" "tier")
            local status=$(extract_tenant_info "$file" "status")
            local created=$(extract_tenant_info "$file" "created_at")
            
            # Apply filters
            if [[ -n "$FILTER_ENVIRONMENT" && "$env" != "$FILTER_ENVIRONMENT" ]]; then
                continue
            fi
            if [[ -n "$FILTER_STATUS" && "$status" != "$FILTER_STATUS" ]]; then
                continue
            fi
            
            # Get real-time status
            local rt_status=$(get_resource_status "$name" "$env")
            
            echo "$name,$env,$tier,$status,$created,$rt_status"
        fi
    done <<< "$files"
}

# Function to show detailed tenant information
show_details() {
    local files="$1"
    
    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            local name=$(extract_tenant_info "$file" "tenant_name")
            local env=$(extract_tenant_info "$file" "environment")
            
            # Apply filters
            if [[ -n "$FILTER_ENVIRONMENT" && "$env" != "$FILTER_ENVIRONMENT" ]]; then
                continue
            fi
            if [[ -n "$FILTER_STATUS" ]]; then
                local status=$(extract_tenant_info "$file" "status")
                if [[ "$status" != "$FILTER_STATUS" ]]; then
                    continue
                fi
            fi
            
            echo ""
            print_header "═══════════════════════════════════════════════════════════════════"
            print_header "  Tenant: $name"
            print_header "═══════════════════════════════════════════════════════════════════"
            
            # Read and display full JSON
            cat "$file" | sed 's/^/  /'
            
            # Show Kubernetes resources
            echo ""
            echo "  Kubernetes Resources:"
            kubectl get all -n "$name" 2>/dev/null | sed 's/^/    /' || echo "    Not running"
            
            # Show S3 bucket info
            echo ""
            echo "  S3 Bucket:"
            local bucket=$(extract_tenant_info "$file" "s3_bucket")
            if [[ -n "$bucket" && "$bucket" != "N/A" ]]; then
                aws s3 ls "s3://${bucket}" --summarize 2>/dev/null | sed 's/^/    /' || echo "    Bucket not accessible"
            else
                echo "    N/A"
            fi
            
            print_header "═══════════════════════════════════════════════════════════════════"
        fi
    done <<< "$files"
}

# Function to show statistics
show_statistics() {
    local files=$(get_tenant_files)
    local total=$(echo "$files" | grep -c ".json" 2>/dev/null || echo "0")
    
    local dev_count=0
    local prod_count=0
    local active_count=0
    
    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            local env=$(extract_tenant_info "$file" "environment")
            local status=$(extract_tenant_info "$file" "status")
            
            if [[ "$env" == "dev" ]]; then
                ((dev_count++))
            elif [[ "$env" == "prod" ]]; then
                ((prod_count++))
            fi
            
            if [[ "$status" == "active" ]]; then
                ((active_count++))
            fi
        fi
    done <<< "$files"
    
    echo ""
    print_info "Statistics:"
    echo "  Total Tenants: $total"
    echo "  Development:   $dev_count"
    echo "  Production:    $prod_count"
    echo "  Active:        $active_count"
    echo ""
}

# Main function
main() {
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --format)
                FORMAT="$2"
                shift 2
                ;;
            --environment)
                FILTER_ENVIRONMENT="$2"
                shift 2
                ;;
            --status)
                FILTER_STATUS="$2"
                shift 2
                ;;
            --details)
                SHOW_DETAILS=true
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
    
    # Create tenants directory if it doesn't exist
    mkdir -p "$PROJECT_ROOT/tenants"
    
    # Get tenant files
    local tenant_files=$(get_tenant_files)
    
    # Display based on format
    case "$FORMAT" in
        table)
            if [[ "$SHOW_DETAILS" == "true" ]]; then
                show_details "$tenant_files"
            else
                format_table "$tenant_files"
            fi
            ;;
        json)
            format_json "$tenant_files"
            ;;
        csv)
            format_csv "$tenant_files"
            ;;
        *)
            print_error "Unknown format: $FORMAT"
            usage
            exit 1
            ;;
    esac
    
    # Show statistics in table mode
    if [[ "$FORMAT" == "table" && "$SHOW_DETAILS" == "false" ]]; then
        show_statistics
    fi
}

# Run main function
main "$@"
