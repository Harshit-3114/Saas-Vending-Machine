# Terraform Main Configuration - Development Environment
# This file orchestrates all modules to create a complete tenant infrastructure

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }

  backend "s3" {
    bucket         = "saas-terraform-state-dev"
    key            = "tenants/${var.tenant_name}/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "saas-terraform-locks-dev"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment   = "dev"
      ManagedBy     = "terraform"
      Project       = "saas-vending-machine"
      Tenant        = var.tenant_name
    }
  }
}

# Data sources
data "aws_eks_cluster" "main" {
  name = var.cluster_name
}

data "aws_eks_cluster_auth" "main" {
  name = var.cluster_name
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.main.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.main.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.main.token
}

# Generate random password for database
resource "random_password" "db_password" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# Generate unique suffix for resources
resource "random_id" "suffix" {
  byte_length = 4
}

# Local values
locals {
  tenant_db_name     = "tenant_${var.tenant_name}_db"
  tenant_db_username = "tenant_${var.tenant_name}_user"
  tenant_db_password = var.db_password != "" ? var.db_password : random_password.db_password.result
  common_tags = merge(var.tags, {
    Tenant      = var.tenant_name
    TenantId    = var.tenant_id
    Environment = var.environment
    Tier        = var.tenant_tier
  })
}

# VPC Module
module "vpc" {
  source = "../../modules/vpc"

  tenant_name       = var.tenant_name
  vpc_cidr          = var.vpc_cidr
  az_count          = 2
  enable_nat_gateway = true
  enable_flow_logs   = true
  cluster_name      = var.cluster_name
  eks_vpc_id        = var.eks_vpc_id
  eks_vpc_cidr      = var.eks_vpc_cidr
  tags              = local.common_tags
}

# IAM Module
module "iam" {
  source = "../../modules/iam"

  tenant_name         = var.tenant_name
  tenant_id           = var.tenant_id
  s3_bucket_name      = module.s3.bucket_name
  eks_oidc_provider   = replace(data.aws_eks_cluster.main.identity[0].oidc[0].issuer, "https://", "")
  enable_kms          = var.enable_kms
  create_instance_profile = false
  tags                = local.common_tags
}

# S3 Module
module "s3" {
  source = "../../modules/s3"

  tenant_name         = var.tenant_name
  tenant_id           = var.tenant_id
  s3_bucket_name      = "saas-tenant-${var.tenant_name}-${var.tenant_id}"
  tenant_iam_role_arn = module.iam.app_role_arn
  enable_versioning   = true
  enable_lifecycle_rules = true
  kms_key_arn         = var.enable_kms ? module.iam.kms_key_arn : ""
  enable_intelligent_tiering = var.tenant_tier == "premium"
  tags                = local.common_tags
}

# EKS Module (creates RDS, etc.)
module "eks" {
  source = "../../modules/eks"

  tenant_name    = var.tenant_name
  tenant_id      = var.tenant_id
  environment    = var.environment
  cluster_name   = var.cluster_name
  vpc_id         = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  public_subnet_ids  = module.vpc.public_subnet_ids
  eks_security_group_id = var.eks_security_group_id
  bastion_cidr   = var.bastion_cidr

  create_database = var.create_database
  db_engine       = var.db_engine
  db_engine_version = var.db_engine_version
  db_instance_class = var.db_instance_class
  db_allocated_storage = var.db_allocated_storage
  db_name         = local.tenant_db_name
  db_username     = local.tenant_db_username
  db_password     = local.tenant_db_password
  db_backup_retention = var.db_backup_retention
  db_enable_performance_insights = var.tenant_tier != "basic"
  rds_monitoring_role_arn = var.rds_monitoring_role_arn

  create_cache    = var.tenant_tier == "premium"
  cache_node_type = var.cache_node_type
  cache_clusters  = var.cache_clusters

  create_dedicated_alb = var.create_dedicated_alb
  domain_name     = var.domain_name
  log_retention_days = var.log_retention_days
  sns_topic_arn   = var.sns_topic_arn

  tags = local.common_tags
}

# Kubernetes Namespace Module
module "tenant_namespace" {
  source = "../../modules/tenant-namespace"

  tenant_name         = var.tenant_name
  tenant_id           = var.tenant_id
  tenant_tier         = var.tenant_tier
  tenant_iam_role_arn = module.iam.app_role_arn
  security_profile    = var.security_profile
  enable_istio        = var.enable_istio
  allow_external_ingress = var.allow_external_ingress
  ingress_namespace   = var.ingress_namespace

  tags = local.common_tags
}
