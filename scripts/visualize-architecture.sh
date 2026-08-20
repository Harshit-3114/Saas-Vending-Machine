#!/bin/bash

# Tenant Architecture Visualization Script
# Generates ASCII art diagrams and exports to various formats

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
NC='\033[0m'

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Output format
OUTPUT_FORMAT="ascii"
TENANT_NAME=""
ENVIRONMENT="dev"
OUTPUT_FILE=""

# Function to print colored output
print_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_header() { echo -e "${CYAN}$1${NC}"; }

# Display usage
usage() {
    cat << EOF
Tenant Architecture Visualization

Usage: $(basename "$0") [OPTIONS]

Options:
    --name TENANT_NAME    Tenant name to visualize (required)
    --environment ENV     Environment (dev|staging|prod) [default: dev]
    --format FORMAT       Output format: ascii|html|markdown|mermaid [default: ascii]
    --output FILE         Output file (optional, prints to stdout if not specified)
    --interactive         Interactive mode with live updates
    --help                Show this help message

Examples:
    $(basename "$0") --name acmecorp --format ascii
    $(basename "$0") --name acmecorp --format html --output architecture.html
    $(basename "$0") --name acmecorp --format markdown --output architecture.md

EOF
}

# Get tenant info
get_tenant_info() {
    local tenant_file="$PROJECT_ROOT/tenants/${TENANT_NAME}.json"
    if [[ ! -f "$tenant_file" ]]; then
        print_error "Tenant '$TENANT_NAME' not found"
        exit 1
    fi
    cat "$tenant_file"
}

# Get real-time AWS resource status
get_aws_resource_status() {
    local resource_type="$1"
    local resource_id="$2"
    
    case "$resource_type" in
        vpc)
            aws ec2 describe-vpcs --vpc-ids "$resource_id" --query 'Vpcs[0].State' --output text 2>/dev/null || echo "unknown"
            ;;
        rds)
            aws rds describe-db-instances --db-instance-identifier "$resource_id" --query 'DBInstances[0].DBInstanceStatus' --output text 2>/dev/null || echo "unknown"
            ;;
        s3)
            aws s3api head-bucket --bucket "$resource_id" 2>/dev/null && echo "available" || echo "not-found"
            ;;
        eks)
            aws eks describe-cluster --name "$resource_id" --query 'cluster.status' --output text 2>/dev/null || echo "unknown"
            ;;
        *)
            echo "unknown"
            ;;
    esac
}

# Get Kubernetes resource status
get_k8s_resource_status() {
    local namespace="$1"
    
    if kubectl get namespace "$namespace" &>/dev/null; then
        local pods=$(kubectl get pods -n "$namespace" --no-headers 2>/dev/null | wc -l)
        local running=$(kubectl get pods -n "$namespace" --field-selector=status.phase=Running --no-headers 2>/dev/null | wc -l)
        echo "Namespace: $namespace | Pods: $running/$pods Running"
    else
        echo "Namespace not found"
    fi
}

# Generate ASCII architecture diagram
generate_ascii_diagram() {
    local tenant_info="$1"
    
    local tenant_id=$(echo "$tenant_info" | grep -o '"tenant_id": "[^"]*"' | cut -d'"' -f4)
    local tier=$(echo "$tenant_info" | grep -o '"tier": "[^"]*"' | cut -d'"' -f4)
    local environment=$(echo "$tenant_info" | grep -o '"environment": "[^"]*"' | cut -d'"' -f4)
    local status=$(echo "$tenant_info" | grep -o '"status": "[^"]*"' | cut -d'"' -f4)
    
    # Get real-time status
    local vpc_status=$(get_aws_resource_status "vpc" "tenant-${TENANT_NAME}-vpc" 2>/dev/null || echo "checking...")
    local k8s_status=$(get_k8s_resource_status "$TENANT_NAME" 2>/dev/null || echo "checking...")
    
    cat << EOF

╔══════════════════════════════════════════════════════════════════════════════╗
║                    TENANT: ${TENANT_NAME^^}                                    ║
║                    ID: ${tenant_id}                                          ║
║                    Tier: ${tier^^} | Environment: ${environment^^} | Status: ${status^^}              ║
╚══════════════════════════════════════════════════════════════════════════════╝

                               ┌─────────────────┐
                               │   🌐 INTERNET    │
                               └────────┬────────┘
                                        │
                               ┌────────▼────────┐
                               │  Route 53 DNS   │
                               │   (Optional)    │
                               └────────┬────────┘
                                        │
╔══════════════════════════════════════════════════════════════════════════════╗
║                         AWS CLOUD INFRASTRUCTURE                              ║
╠══════════════════════════════════════════════════════════════════════════════╣
║                                                                              ║
║  ┌─────────────────────────────────────────────────────────────────────┐     ║
║  │                     VPC: tenant-${TENANT_NAME}-vpc                     │     ║
║  │                     CIDR: 10.x.x.x/24                                  │     ║
║  │                     Status: ${vpc_status}                                          │     ║
║  │  ┌─────────────────────────┐  ┌─────────────────────────────────┐   │     ║
║  │  │   Public Subnets        │  │   Private Subnets               │   │     ║
║  │  │   ┌─────────────────┐   │  │   ┌─────────────────────────┐   │   │     ║
║  │  │   │  NAT Gateway    │   │  │   │                         │   │   │     ║
║  │  │   │  Internet GW    │   │  │   │   EKS Worker Nodes      │   │   │     ║
║  │  │   └─────────────────┘   │  │   │   ┌─────────────────┐   │   │   │     ║
║  │  │                         │  │   │   │  ${TENANT_NAME} Pods  │   │   │   │     ║
║  │  │   ┌─────────────────┐   │  │   │   │  ┌───────────┐  │   │   │   │     ║
║  │  │   │ Application LB  │◄──┼──┼───┼───┼──┤│ Containers│  │   │   │   │     ║
║  │  │   │   (Optional)    │   │  │   │   │  └───────────┘  │   │   │   │     ║
║  │  │   └─────────────────┘   │  │   │   └─────────────────┘   │   │   │     ║
║  │  └─────────────────────────┘  │   └─────────────────────────┘   │     ║
║  └─────────────────────────────────────────────────────────────────────┘     ║
║                                                                              ║
║  ┌─────────────────────────────────────────────────────────────────────┐     ║
║  │                      DATA & STORAGE LAYER                           │     ║
║  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────────────┐│     ║
║  │  │ RDS Database │  │  ElastiCache │  │         S3 Bucket            ││     ║
║  │  │  PostgreSQL  │  │   (Redis)    │  │   saas-tenant-${TENANT_NAME}-*   ││     ║
║  │  │              │  │  (Premium)   │  │                              ││     ║
║  │  │ tenant_${TENANT_NAME}_db│  │              │  │  - uploads/                  ││     ║
║  │  │              │  │              │  │  - exports/                  ││     ║
║  │  │ Status: ...  │  │ Status: ...  │  │  - backups/                  ││     ║
║  │  └──────────────┘  └──────────────┘  │  - logs/                     ││     ║
║  │                                      └──────────────────────────────┘│     ║
║  └─────────────────────────────────────────────────────────────────────┘     ║
║                                                                              ║
║  ┌─────────────────────────────────────────────────────────────────────┐     ║
║  │                      IDENTITY & SECURITY                            │     ║
║  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐               │     ║
║  │  │   IAM Role   │  │    KMS Key   │  │ Secrets Mgr  │               │     ║
║  │  │ tenant-${TENANT_NAME}  │  │ (Encryption) │  │   Credentials│               │     ║
║  │  │   -role      │  │              │  │              │               │     ║
║  │  │   IRSA       │  │              │  │              │               │     ║
║  │  └──────────────┘  └──────────────┘  └──────────────┘               │     ║
║  └─────────────────────────────────────────────────────────────────────┘     ║
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝

╔══════════════════════════════════════════════════════════════════════════════╗
║                     KUBERNETES RESOURCES                                      ║
╠══════════════════════════════════════════════════════════════════════════════╣
║  Namespace: ${TENANT_NAME}                                                     ║
║  Status: ${k8s_status}                                                    ║
╠══════════════════════════════════════════════════════════════════════════════╣
║                                                                              ║
║  Resources:                                                                  ║
$(kubectl get all -n "$TENANT_NAME" --no-headers 2>/dev/null | sed 's/^/║    /' || echo "║    (Not deployed or no access)")
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝

╔══════════════════════════════════════════════════════════════════════════════╗
║                     NETWORK POLICIES                                          ║
╠══════════════════════════════════════════════════════════════════════════════╣
║  Ingress: Default deny + selective allow                                      ║
║  Egress:  Allowed to necessary endpoints only                               ║
║  Cross-tenant: Blocked                                                      ║
╚══════════════════════════════════════════════════════════════════════════════╝

╔══════════════════════════════════════════════════════════════════════════════╗
║                     RESOURCE ALLOCATION (${tier^^} TIER)                             ║
╠══════════════════════════════════════════════════════════════════════════════╣
$(generate_tier_specs "$tier")
╚══════════════════════════════════════════════════════════════════════════════╝

╔══════════════════════════════════════════════════════════════════════════════╗
║                     ACCESS ENDPOINTS                                          ║
╠══════════════════════════════════════════════════════════════════════════════╣
║  Application: https://${TENANT_NAME}.saas-platform.example.com                ║
║  API:         https://api-${TENANT_NAME}.saas-platform.example.com            ║
╚══════════════════════════════════════════════════════════════════════════════╝

EOF
}

# Generate tier specifications
generate_tier_specs() {
    local tier="$1"
    
    case "$tier" in
        basic)
            cat << EOF
║  Compute:     CPU: 1 cores, Memory: 2Gi                                       ║
║  Storage:     Database: 20GB, S3: Standard                                    ║
║  Scaling:     Replicas: 1-3, No HPA                                         ║
║  Database:    db.t3.micro                                                   ║
║  Cache:       Not included                                                  ║
║  Backup:      7 days retention                                              ║
EOF
            ;;
        standard)
            cat << EOF
║  Compute:     CPU: 4 cores, Memory: 8Gi                                       ║
║  Storage:     Database: 100GB, S3: Standard                                   ║
║  Scaling:     Replicas: 2-10, HPA enabled                                   ║
║  Database:    db.t3.medium                                                  ║
║  Cache:       Not included                                                  ║
║  Backup:      7 days retention                                              ║
EOF
            ;;
        premium)
            cat << EOF
║  Compute:     CPU: 16 cores, Memory: 32Gi                                     ║
║  Storage:     Database: 500GB, S3: Intelligent Tiering                        ║
║  Scaling:     Replicas: 3-50, HPA enabled                                   ║
║  Database:    db.r5.xlarge                                                  ║
║  Cache:       Redis ElastiCache cluster                                     ║
║  Backup:      30 days retention                                             ║
║  Features:    Dedicated ALB, Object Lock, Enhanced Monitoring            ║
EOF
            ;;
    esac
}

# Generate HTML diagram
generate_html_diagram() {
    local tenant_info="$1"
    local tenant_id=$(echo "$tenant_info" | grep -o '"tenant_id": "[^"]*"' | cut -d'"' -f4)
    local tier=$(echo "$tenant_info" | grep -o '"tier": "[^"]*"' | cut -d'"' -f4)
    local environment=$(echo "$tenant_info" | grep -o '"environment": "[^"]*"' | cut -d'"' -f4)
    
    cat << 'EOF' > "$OUTPUT_FILE"
<!DOCTYPE html>
<html>
<head>
    <title>Tenant Architecture - TENANT_NAME</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 1200px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #333; border-bottom: 3px solid #007acc; padding-bottom: 10px; }
        .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 20px; border-radius: 8px; margin-bottom: 20px; }
        .tier-basic { border-left: 4px solid #28a745; }
        .tier-standard { border-left: 4px solid #ffc107; }
        .tier-premium { border-left: 4px solid #dc3545; }
        .resource-box { background: #f8f9fa; border: 1px solid #dee2e6; padding: 15px; margin: 10px 0; border-radius: 4px; }
        .status-ok { color: #28a745; }
        .status-warning { color: #ffc107; }
        .status-error { color: #dc3545; }
        .diagram { text-align: center; margin: 20px 0; }
        pre { background: #f4f4f4; padding: 15px; border-radius: 4px; overflow-x: auto; }
        table { width: 100%; border-collapse: collapse; margin: 20px 0; }
        th, td { padding: 12px; text-align: left; border-bottom: 1px solid #ddd; }
        th { background: #007acc; color: white; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🚀 Tenant: TENANT_NAME</h1>
            <p>ID: TENANT_ID | Tier: TIER | Environment: ENVIRONMENT</p>
        </div>
        
        <h2>Infrastructure Overview</h2>
        <div class="diagram tier-TIER">
            <pre>
                ┌──────────────┐
                │   Internet   │
                └──────┬───────┘
                       │
                ┌──────┴───────┐
                │  Route 53    │
                └──────┬───────┘
                       │
        ┌──────────────┴──────────────┐
        │           VPC               │
        │  ┌─────────────────────┐   │
        │  │  Public Subnets     │   │
        │  │  - ALB              │   │
        │  │  - NAT Gateway      │   │
        │  └─────────────────────┘   │
        │  ┌─────────────────────┐   │
        │  │  Private Subnets    │   │
        │  │  - EKS Nodes        │   │
        │  │  - RDS              │   │
        │  │  - ElastiCache      │   │
        │  └─────────────────────┘   │
        └───────────────────────────┘
            </pre>
        </div>
        
        <h2>Resources</h2>
        <table>
            <tr><th>Resource</th><th>Name</th><th>Status</th></tr>
            <tr><td>VPC</td><td>tenant-TENANT_NAME-vpc</td><td class="status-ok">Active</td></tr>
            <tr><td>EKS Namespace</td><td>TENANT_NAME</td><td class="status-ok">Active</td></tr>
            <tr><td>Database</td><td>tenant_TENANT_NAME_db</td><td class="status-ok">Available</td></tr>
            <tr><td>S3 Bucket</td><td>saas-tenant-TENANT_NAME-...</td><td class="status-ok">Active</td></tr>
            <tr><td>IAM Role</td><td>tenant-TENANT_NAME-role</td><td class="status-ok">Active</td></tr>
        </table>
        
        <h2>Access URLs</h2>
        <div class="resource-box">
            <p><strong>Application:</strong> <a href="https://TENANT_NAME.saas-platform.example.com">https://TENANT_NAME.saas-platform.example.com</a></p>
            <p><strong>API:</strong> <a href="https://api-TENANT_NAME.saas-platform.example.com">https://api-TENANT_NAME.saas-platform.example.com</a></p>
        </div>
    </div>
</body>
</html>
EOF
    sed -i "s/TENANT_NAME/$TENANT_NAME/g; s/TENANT_ID/$tenant_id/g; s/TIER/$tier/g; s/ENVIRONMENT/$environment/g" "$OUTPUT_FILE"
    print_success "HTML diagram saved to: $OUTPUT_FILE"
}

# Generate Markdown diagram
generate_markdown_diagram() {
    local tenant_info="$1"
    local tenant_id=$(echo "$tenant_info" | grep -o '"tenant_id": "[^"]*"' | cut -d'"' -f4)
    local tier=$(echo "$tenant_info" | grep -o '"tier": "[^"]*"' | cut -d'"' -f4)
    local environment=$(echo "$tenant_info" | grep -o '"environment": "[^"]*"' | cut -d'"' -f4)
    
    cat << EOF > "$OUTPUT_FILE"
# 🚀 Tenant Architecture: ${TENANT_NAME}

## Overview

| Property | Value |
|----------|-------|
| **Tenant Name** | ${TENANT_NAME} |
| **Tenant ID** | ${tenant_id} |
| **Tier** | ${tier} |
| **Environment** | ${environment} |
| **Created** | $(date) |

## Architecture Diagram

\`\`\`
                    ┌──────────────┐
                    │   Internet   │
                    └──────┬───────┘
                           │
                    ┌──────┴───────┐
                    │  Route 53    │
                    └──────┬───────┘
                           │
            ┌──────────────┴──────────────┐
            │           VPC               │
            │  CIDR: 10.x.x.x/24          │
            │                             │
            │  ┌─────────────────────┐     │
            │  │  Public Subnets     │     │
            │  │  - Application LB   │     │
            │  │  - NAT Gateway      │     │
            │  └─────────────────────┘     │
            │                             │
            │  ┌─────────────────────┐     │
            │  │  Private Subnets    │     │
            │  │  - EKS Nodes        │     │
            │  │  - RDS Database     │     │
            │  │  - ElastiCache      │     │
            │  └─────────────────────┘     │
            └───────────────────────────────┘
\`\`\`

## Resources

### Compute
- **EKS Namespace**: ${TENANT_NAME}
- **Worker Nodes**: Managed node group
- **Pod Replicas**: Variable based on tier

### Networking
- **VPC**: tenant-${TENANT_NAME}-vpc
- **Subnets**: Public and Private across multiple AZs
- **Security Groups**: Tenant-specific with least privilege
- **Network Policies**: Default deny, selective allow

### Data Storage
- **Database**: RDS PostgreSQL (tenant_${TENANT_NAME}_db)
- **Cache**: ElastiCache Redis (Premium tier only)
- **Object Storage**: S3 bucket with encryption

### Security
- **IAM Role**: tenant-${TENANT_NAME}-role
- **KMS Key**: For encryption at rest
- **Secrets Manager**: Database credentials
- **IRSA**: IAM Roles for Service Accounts

## Access Endpoints

- **Application**: https://${TENANT_NAME}.saas-platform.example.com
- **API**: https://api-${TENANT_NAME}.saas-platform.example.com

## Resource Allocation

$(generate_tier_markdown "$tier")

## Monitoring

- CloudWatch Logs: Enabled
- CloudWatch Metrics: Enabled
- VPC Flow Logs: Enabled

## Backup & Recovery

- RDS Automated Backups: Enabled
- S3 Versioning: Enabled
- Cross-region backup: Configurable

---
*Generated: $(date)*
*SaaS Vending Machine*
EOF
    print_success "Markdown diagram saved to: $OUTPUT_FILE"
}

# Generate tier markdown table
generate_tier_markdown() {
    local tier="$1"
    
    case "$tier" in
        basic)
            cat << EOF
| Resource | Allocation |
|----------|------------|
| CPU | 1 core |
| Memory | 2Gi |
| Database | db.t3.micro |
| Storage | 20GB |
| Replicas | 1-3 |
| Cache | Not included |
EOF
            ;;
        standard)
            cat << EOF
| Resource | Allocation |
|----------|------------|
| CPU | 4 cores |
| Memory | 8Gi |
| Database | db.t3.medium |
| Storage | 100GB |
| Replicas | 2-10 |
| Cache | Not included |
| HPA | Enabled |
EOF
            ;;
        premium)
            cat << EOF
| Resource | Allocation |
|----------|------------|
| CPU | 16 cores |
| Memory | 32Gi |
| Database | db.r5.xlarge |
| Storage | 500GB |
| Replicas | 3-50 |
| Cache | ElastiCache Redis |
| HPA | Enabled |
| Dedicated ALB | Yes |
| Object Lock | Yes |
| Enhanced Monitoring | Yes |
EOF
            ;;
    esac
}

# Generate Mermaid diagram
generate_mermaid_diagram() {
    local tenant_info="$1"
    local tenant_id=$(echo "$tenant_info" | grep -o '"tenant_id": "[^"]*"' | cut -d'"' -f4)
    local tier=$(echo "$tenant_info" | grep -o '"tier": "[^"]*"' | cut -d'"' -f4)
    
    cat << EOF > "$OUTPUT_FILE"
# Tenant Architecture Diagram: ${TENANT_NAME}

\`\`\`mermaid
graph TB
    Internet[Internet]
    Route53[Route 53 DNS]
    
    subgraph AWS[VPC: tenant-${TENANT_NAME}-vpc]
        subgraph Public[Public Subnets]
            ALB[Application Load Balancer]
            NAT[NAT Gateway]
        end
        
        subgraph Private[Private Subnets]
            subgraph EKS[EKS Cluster]
                NS[Namespace: ${TENANT_NAME}]
                Pods[Application Pods]
                NS --> Pods
            end
            
            subgraph Data[Data Layer]
                RDS[(RDS PostgreSQL)]
                S3[S3 Bucket]
            end
        end
        
        subgraph Security[Security]
            IAM[IAM Role]
            KMS[KMS Key]
            SM[Secrets Manager]
        end
    end
    
    Internet -->|HTTPS| Route53
    Route53 -->|DNS| ALB
    ALB -->|Proxy| Pods
    NAT -->|Egress| Internet
    Pods -->|Read/Write| RDS
    Pods -->|CRUD| S3
    Pods -.->|Assume Role| IAM
    IAM -.->|Encrypt/Decrypt| KMS
    RDS -.->|Credentials| SM
    S3 -.->|Encryption| KMS
\`\`\`

## Tenant Information

- **Name**: ${TENANT_NAME}
- **ID**: ${tenant_id}
- **Tier**: ${tier}
- **VPC**: tenant-${TENANT_NAME}-vpc
- **Database**: tenant_${TENANT_NAME}_db
- **S3 Bucket**: saas-tenant-${TENANT_NAME}-*

EOF
    print_success "Mermaid diagram saved to: $OUTPUT_FILE"
}

# Interactive mode with live updates
interactive_mode() {
    print_header "Interactive Architecture Monitor for: $TENANT_NAME"
    print_info "Press Ctrl+C to exit"
    echo ""
    
    while true; do
        clear
        print_header "═══════════════════════════════════════════════════════════════════════"
        print_header "                  LIVE ARCHITECTURE MONITOR"
        print_header "═══════════════════════════════════════════════════════════════════════"
        echo ""
        print_info "Tenant: $TENANT_NAME | Environment: $ENVIRONMENT"
        echo ""
        
        local tenant_info=$(get_tenant_info 2>/dev/null || echo '{}')
        
        # Display ASCII art
        generate_ascii_diagram "$tenant_info"
        
        print_info "Refreshing in 30 seconds... (Ctrl+C to exit)"
        sleep 30
    done
}

# Main function
main() {
    # Parse arguments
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
            --format)
                OUTPUT_FORMAT="$2"
                shift 2
                ;;
            --output)
                OUTPUT_FILE="$2"
                shift 2
                ;;
            --interactive)
                interactive_mode
                exit 0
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
    
    # Get tenant info
    local tenant_info=$(get_tenant_info)
    
    # Generate output based on format
    case "$OUTPUT_FORMAT" in
        ascii)
            if [[ -n "$OUTPUT_FILE" ]]; then
                generate_ascii_diagram "$tenant_info" > "$OUTPUT_FILE"
                print_success "ASCII diagram saved to: $OUTPUT_FILE"
            else
                generate_ascii_diagram "$tenant_info"
            fi
            ;;
        html)
            if [[ -z "$OUTPUT_FILE" ]]; then
                OUTPUT_FILE="${TENANT_NAME}-architecture.html"
            fi
            generate_html_diagram "$tenant_info"
            ;;
        markdown|md)
            if [[ -z "$OUTPUT_FILE" ]]; then
                OUTPUT_FILE="${TENANT_NAME}-architecture.md"
            fi
            generate_markdown_diagram "$tenant_info"
            ;;
        mermaid)
            if [[ -z "$OUTPUT_FILE" ]]; then
                OUTPUT_FILE="${TENANT_NAME}-architecture.mmd"
            fi
            generate_mermaid_diagram "$tenant_info"
            ;;
        *)
            print_error "Unknown format: $OUTPUT_FORMAT"
            print_info "Supported formats: ascii, html, markdown, mermaid"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"