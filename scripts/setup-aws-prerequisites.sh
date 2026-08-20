#!/bin/bash

# AWS Prerequisites Setup Script
# This script creates all required AWS infrastructure before running the vending machine
# Run this once per environment to set up: EKS Cluster, S3 State Bucket, DynamoDB Lock Table

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration
AWS_REGION="${AWS_DEFAULT_REGION:-us-east-1}"
ENVIRONMENT="${1:-dev}"
PROJECT_NAME="saas-vending-machine"
CLUSTER_NAME="${PROJECT_NAME}-cluster-${ENVIRONMENT}"
STATE_BUCKET="${PROJECT_NAME}-terraform-state-${ENVIRONMENT}"
LOCK_TABLE="${PROJECT_NAME}-terraform-locks-${ENVIRONMENT}"

# Function to print colored output
print_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_header() { echo -e "${CYAN}$1${NC}"; }

# Check AWS credentials
check_aws_credentials() {
    print_info "Checking AWS credentials..."
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials not configured. Run 'aws configure' first."
        exit 1
    fi
    local account=$(aws sts get-caller-identity --query 'Account' --output text)
    local user=$(aws sts get-caller-identity --query 'Arn' --output text | cut -d'/' -f2)
    print_success "AWS credentials valid (Account: $account, User: $user)"
}

# Create S3 bucket for Terraform state
create_state_bucket() {
    print_info "Creating S3 bucket for Terraform state: $STATE_BUCKET"
    
    if aws s3api head-bucket --bucket "$STATE_BUCKET" --region "$AWS_REGION" 2>/dev/null; then
        print_warning "S3 bucket $STATE_BUCKET already exists"
        return 0
    fi
    
    # Create bucket (us-east-1 doesn't need LocationConstraint)
    if [[ "$AWS_REGION" == "us-east-1" ]]; then
        aws s3api create-bucket \
            --bucket "$STATE_BUCKET" \
            --region "$AWS_REGION"
    else
        aws s3api create-bucket \
            --bucket "$STATE_BUCKET" \
            --region "$AWS_REGION" \
            --create-bucket-configuration LocationConstraint="$AWS_REGION"
    fi
    
    # Enable versioning
    aws s3api put-bucket-versioning \
        --bucket "$STATE_BUCKET" \
        --versioning-configuration Status=Enabled
    
    # Enable encryption
    aws s3api put-bucket-encryption \
        --bucket "$STATE_BUCKET" \
        --server-side-encryption-configuration '{
            "Rules": [{
                "ApplyServerSideEncryptionByDefault": {
                    "SSEAlgorithm": "AES256"
                },
                "BucketKeyEnabled": true
            }]
        }'
    
    # Block public access
    aws s3api put-public-access-block \
        --bucket "$STATE_BUCKET" \
        --public-access-block-configuration \
        BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
    
    print_success "S3 bucket created and configured: $STATE_BUCKET"
}

# Create DynamoDB table for state locking
create_lock_table() {
    print_info "Creating DynamoDB table for state locking: $LOCK_TABLE"
    
    if aws dynamodb describe-table --table-name "$LOCK_TABLE" --region "$AWS_REGION" 2>/dev/null; then
        print_warning "DynamoDB table $LOCK_TABLE already exists"
        return 0
    fi
    
    aws dynamodb create-table \
        --table-name "$LOCK_TABLE" \
        --attribute-definitions AttributeName=LockID,AttributeType=S \
        --key-schema AttributeName=LockID,KeyType=HASH \
        --billing-mode PAY_PER_REQUEST \
        --region "$AWS_REGION"
    
    # Wait for table to be active
    print_info "Waiting for DynamoDB table to be active..."
    aws dynamodb wait table-exists --table-name "$LOCK_TABLE" --region "$AWS_REGION"
    
    print_success "DynamoDB table created: $LOCK_TABLE"
}

# Create VPC for EKS
create_vpc() {
    print_info "Creating VPC for EKS cluster..."
    
    local vpc_cidr="10.0.0.0/16"
    
    # Check if VPC already exists
    local existing_vpc=$(aws ec2 describe-vpcs \
        --filters "Name=tag:Name,Values=${CLUSTER_NAME}-vpc" \
        --query 'Vpcs[0].VpcId' --output text --region "$AWS_REGION" 2>/dev/null || echo "None")
    
    if [[ "$existing_vpc" != "None" && -n "$existing_vpc" ]]; then
        print_warning "VPC already exists: $existing_vpc"
        echo "$existing_vpc"
        return 0
    fi
    
    # Create VPC
    local vpc_id=$(aws ec2 create-vpc \
        --cidr-block "$vpc_cidr" \
        --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${CLUSTER_NAME}-vpc},{Key=Environment,Value=${ENVIRONMENT}},{Key=Project,Value=${PROJECT_NAME}}]" \
        --query 'Vpc.VpcId' --output text --region "$AWS_REGION")
    
    # Enable DNS
    aws ec2 modify-vpc-attribute --vpc-id "$vpc_id" --enable-dns-hostnames
    aws ec2 modify-vpc-attribute --vpc-id "$vpc_id" --enable-dns-support
    
    print_success "VPC created: $vpc_id"
    echo "$vpc_id"
}

# Create subnets for EKS
create_subnets() {
    local vpc_id="$1"
    print_info "Creating subnets for EKS..."
    
    # Get availability zones
    local azs=$(aws ec2 describe-availability-zones \
        --filters "Name=state,Values=available" \
        --query 'AvailabilityZones[?ZoneType==`availability-zone`].ZoneName' \
        --output text --region "$AWS_REGION" | head -3)
    
    local subnet_ids=""
    local index=0
    
    for az in $azs; do
        # Public subnet
        local public_cidr="10.0.${index}.0/24"
        local public_subnet=$(aws ec2 create-subnet \
            --vpc-id "$vpc_id" \
            --cidr-block "$public_cidr" \
            --availability-zone "$az" \
            --tag-specifications "ResourceType=subnet,Tags=[
                {Key=Name,Value=${CLUSTER_NAME}-public-${index}},
                {Key=Environment,Value=${ENVIRONMENT}},
                {Key=kubernetes.io/role/elb,Value=1},
                {Key=kubernetes.io/cluster/${CLUSTER_NAME},Value=shared}
            ]" \
            --query 'Subnet.SubnetId' --output text --region "$AWS_REGION")
        
        # Private subnet
        local private_cidr="10.0.${index}1.0/24"
        local private_subnet=$(aws ec2 create-subnet \
            --vpc-id "$vpc_id" \
            --cidr-block "$private_cidr" \
            --availability-zone "$az" \
            --tag-specifications "ResourceType=subnet,Tags=[
                {Key=Name,Value=${CLUSTER_NAME}-private-${index}},
                {Key=Environment,Value=${ENVIRONMENT}},
                {Key=kubernetes.io/role/internal-elb,Value=1},
                {Key=kubernetes.io/cluster/${CLUSTER_NAME},Value=shared}
            ]" \
            --query 'Subnet.SubnetId' --output text --region "$AWS_REGION")
        
        subnet_ids="$subnet_ids $public_subnet $private_subnet"
        ((index++))
    done
    
    print_success "Subnets created"
    echo "$subnet_ids"
}

# Create Internet Gateway and NAT Gateway
create_gateways() {
    local vpc_id="$1"
    print_info "Creating Internet Gateway and NAT Gateway..."
    
    # Check if IGW exists
    local igw_id=$(aws ec2 describe-internet-gateways \
        --filters "Name=attachment.vpc-id,Values=$vpc_id" \
        --query 'InternetGateways[0].InternetGatewayId' --output text --region "$AWS_REGION" 2>/dev/null || echo "None")
    
    if [[ "$igw_id" == "None" || -z "$igw_id" ]]; then
        igw_id=$(aws ec2 create-internet-gateway \
            --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=${CLUSTER_NAME}-igw}]" \
            --query 'InternetGateway.InternetGatewayId' --output text --region "$AWS_REGION")
        aws ec2 attach-internet-gateway --internet-gateway-id "$igw_id" --vpc-id "$vpc_id" --region "$AWS_REGION"
    fi
    
    print_success "Gateways configured"
}

# Create EKS Cluster
create_eks_cluster() {
    local vpc_id="$1"
    print_info "Creating EKS cluster: $CLUSTER_NAME"
    
    # Check if cluster exists
    if aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" 2>/dev/null; then
        print_warning "EKS cluster $CLUSTER_NAME already exists"
        return 0
    fi
    
    # Get subnet IDs
    local subnet_ids=$(aws ec2 describe-subnets \
        --filters "Name=vpc-id,Values=$vpc_id" "Name=tag:Name,Values=${CLUSTER_NAME}-*" \
        --query 'Subnets[*].SubnetId' --output text --region "$AWS_REGION")
    
    # Create IAM role for EKS
    local eks_role_name="${CLUSTER_NAME}-eks-role"
    if ! aws iam get-role --role-name "$eks_role_name" 2>/dev/null; then
        print_info "Creating IAM role for EKS..."
        
        local trust_policy='{
            "Version": "2012-10-17",
            "Statement": [{
                "Effect": "Allow",
                "Principal": {"Service": "eks.amazonaws.com"},
                "Action": "sts:AssumeRole"
            }]
        }'
        
        aws iam create-role \
            --role-name "$eks_role_name" \
            --assume-role-policy-document "$trust_policy"
        
        aws iam attach-role-policy \
            --role-name "$eks_role_name" \
            --policy-arn arn:aws:iam::aws:policy/AmazonEKSClusterPolicy
    fi
    
    local role_arn=$(aws iam get-role --role-name "$eks_role_name" --query 'Role.Arn' --output text)
    
    # Create EKS cluster
    print_info "Creating EKS cluster (this may take 10-15 minutes)..."
    aws eks create-cluster \
        --name "$CLUSTER_NAME" \
        --role-arn "$role_arn" \
        --resources-vpc-config subnetIds=$(echo "$subnet_ids" | tr ' ' ','),endpointPublicAccess=true,endpointPrivateAccess=true \
        --kubernetes-version "1.28" \
        --region "$AWS_REGION"
    
    # Wait for cluster to be active
    print_info "Waiting for EKS cluster to be active..."
    aws eks wait cluster-active --name "$CLUSTER_NAME" --region "$AWS_REGION"
    
    print_success "EKS cluster created: $CLUSTER_NAME"
}

# Create managed node group
create_node_group() {
    print_info "Creating managed node group..."
    
    # Check if node group exists
    if aws eks list-nodegroups --cluster-name "$CLUSTER_NAME" --region "$AWS_REGION" 2>/dev/null | grep -q "${CLUSTER_NAME}-nodes"; then
        print_warning "Node group already exists"
        return 0
    fi
    
    # Create IAM role for node group
    local node_role_name="${CLUSTER_NAME}-node-role"
    if ! aws iam get-role --role-name "$node_role_name" 2>/dev/null; then
        local trust_policy='{
            "Version": "2012-10-17",
            "Statement": [{
                "Effect": "Allow",
                "Principal": {"Service": "ec2.amazonaws.com"},
                "Action": "sts:AssumeRole"
            }]
        }'
        
        aws iam create-role \
            --role-name "$node_role_name" \
            --assume-role-policy-document "$trust_policy"
        
        aws iam attach-role-policy --role-name "$node_role_name" --policy-arn arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy
        aws iam attach-role-policy --role-name "$node_role_name" --policy-arn arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy
        aws iam attach-role-policy --role-name "$node_role_name" --policy-arn arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly
    fi
    
    local node_role_arn=$(aws iam get-role --role-name "$node_role_name" --query 'Role.Arn' --output text)
    
    # Get subnet IDs (private subnets only)
    local vpc_id=$(aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" \
        --query 'cluster.resourcesVpcConfig.vpcId' --output text)
    local subnet_ids=$(aws ec2 describe-subnets \
        --filters "Name=vpc-id,Values=$vpc_id" "Name=tag:Name,Values=${CLUSTER_NAME}-private-*" \
        --query 'Subnets[*].SubnetId' --output text --region "$AWS_REGION")
    
    # Create node group
    aws eks create-nodegroup \
        --cluster-name "$CLUSTER_NAME" \
        --nodegroup-name "${CLUSTER_NAME}-nodes" \
        --node-role "$node_role_arn" \
        --subnets $(echo "$subnet_ids" | tr ' ' ' ') \
        --instance-types t3.medium \
        --scaling-config minSize=2,maxSize=5,desiredSize=2 \
        --disk-size 20 \
        --region "$AWS_REGION"
    
    print_info "Waiting for node group to be active..."
    aws eks wait nodegroup-active \
        --cluster-name "$CLUSTER_NAME" \
        --nodegroup-name "${CLUSTER_NAME}-nodes" \
        --region "$AWS_REGION"
    
    print_success "Node group created"
}

# Update kubeconfig
update_kubeconfig() {
    print_info "Updating kubeconfig..."
    aws eks update-kubeconfig \
        --region "$AWS_REGION" \
        --name "$CLUSTER_NAME"
    print_success "kubeconfig updated"
}

# Create OIDC provider for IRSA
create_oidc_provider() {
    print_info "Creating OIDC provider for IRSA..."
    
    # Get OIDC URL
    local oidc_url=$(aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" \
        --query 'cluster.identity.oidc.issuer' --output text)
    
    if [[ -z "$oidc_url" || "$oidc_url" == "None" ]]; then
        print_warning "Could not get OIDC URL"
        return 0
    fi
    
    local oidc_issuer="${oidc_url#https://}"
    
    # Check if provider exists
    if aws iam list-open-id-connect-providers 2>/dev/null | grep -q "$oidc_issuer"; then
        print_warning "OIDC provider already exists"
        return 0
    fi
    
    # Get thumbprint
    local thumbprint=$(openssl s_client -servername "$oidc_issuer" -showcerts -connect "$oidc_issuer:443" 2>/dev/null |
        openssl x509 -fingerprint -sha1 -noout 2>/dev/null |
        sed 's/SHA1 Fingerprint=//g' | tr -d ':' | tr '[:upper:]' '[:lower:]')
    
    # Create OIDC provider
    aws iam create-open-id-connect-provider \
        --url "$oidc_url" \
        --thumbprint-list "$thumbprint" \
        --client-id-list sts.amazonaws.com
    
    print_success "OIDC provider created"
}

# Update .env.example file
update_env_file() {
    print_info "Updating environment configuration..."
    
    cat > "$(dirname "$0")/../.env" << EOF
# SaaS Vending Machine - Environment Configuration
# Auto-generated by setup-aws-prerequisites.sh

# AWS Configuration
AWS_DEFAULT_REGION=${AWS_REGION}
AWS_DEFAULT_OUTPUT=json

# Pre-existing Infrastructure Configuration
TF_STATE_BUCKET_DEV=${PROJECT_NAME}-terraform-state-dev
TF_STATE_BUCKET_PROD=${PROJECT_NAME}-terraform-state-prod
TF_LOCK_TABLE_DEV=${PROJECT_NAME}-terraform-locks-dev
TF_LOCK_TABLE_PROD=${PROJECT_NAME}-terraform-locks-prod
EKS_CLUSTER_DEV=${PROJECT_NAME}-cluster-dev
EKS_CLUSTER_PROD=${PROJECT_NAME}-cluster-prod

# Default Tenant Configuration
DEFAULT_ENVIRONMENT=dev
DEFAULT_REGION=${AWS_REGION}
DEFAULT_TIER=standard

# Security Settings
ENABLE_KMS=true
SECURITY_PROFILE=restricted

# Logging
LOG_RETENTION_DAYS=7
EOF
    
    print_success "Environment file created: .env"
}

# Main function
main() {
    print_header "╔════════════════════════════════════════════════════════════╗"
    print_header "║      AWS PREREQUISITES SETUP FOR SaaS VENDING MACHINE      ║"
    print_header "╚════════════════════════════════════════════════════════════╝"
    echo ""
    
    if [[ -n "$1" ]]; then
        ENVIRONMENT="$1"
    fi
    
    print_info "Environment: $ENVIRONMENT"
    print_info "Region: $AWS_REGION"
    print_info "Cluster: $CLUSTER_NAME"
    echo ""
    
    # Step 1: Check AWS credentials
    check_aws_credentials
    
    # Step 2: Create S3 bucket for Terraform state
    create_state_bucket
    
    # Step 3: Create DynamoDB table for state locking
    create_lock_table
    
    # Step 4: Create VPC
    local vpc_id=$(create_vpc)
    
    # Step 5: Create Subnets
    create_subnets "$vpc_id"
    
    # Step 6: Create Gateways
    create_gateways "$vpc_id"
    
    # Step 7: Create EKS Cluster
    create_eks_cluster "$vpc_id"
    
    # Step 8: Create Node Group
    create_node_group
    
    # Step 9: Create OIDC Provider
    create_oidc_provider
    
    # Step 10: Update kubeconfig
    update_kubeconfig
    
    # Step 11: Update environment file
    update_env_file
    
    echo ""
    print_header "╔════════════════════════════════════════════════════════════╗"
    print_header "║                   SETUP COMPLETE!                          ║"
    print_header "╚════════════════════════════════════════════════════════════╝"
    echo ""
    print_success "AWS Prerequisites have been set up successfully!"
    echo ""
    print_info "Summary:"
    echo "  - S3 State Bucket: $STATE_BUCKET"
    echo "  - DynamoDB Lock Table: $LOCK_TABLE"
    echo "  - EKS Cluster: $CLUSTER_NAME"
    echo "  - Environment file: .env"
    echo ""
    print_info "Next steps:"
    echo "  1. Review and customize the .env file"
    echo "  2. Run: ./start.sh setup"
    echo "  3. Create your first tenant: ./start.sh create --name mytenant"
    echo ""
}

# Run main function
main "$@"