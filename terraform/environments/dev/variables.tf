# Variables for Development Environment

variable "tenant_name" {
  description = "Name of the tenant"
  type        = string
}

variable "tenant_id" {
  description = "Unique ID of the tenant"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "tenant_tier" {
  description = "Tenant tier (basic, standard, premium)"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["basic", "standard", "premium"], var.tenant_tier)
    error_message = "Tenant tier must be basic, standard, or premium."
  }
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the tenant VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "saas-cluster-dev"
}

variable "eks_vpc_id" {
  description = "VPC ID of the EKS cluster (for peering)"
  type        = string
  default     = ""
}

variable "eks_vpc_cidr" {
  description = "CIDR block of the EKS VPC"
  type        = string
  default     = ""
}

variable "eks_security_group_id" {
  description = "Security group ID of the EKS cluster"
  type        = string
  default     = ""
}

variable "bastion_cidr" {
  description = "CIDR block for bastion host access"
  type        = string
  default     = "10.0.0.0/8"
}

# Database configuration
variable "create_database" {
  description = "Create RDS database for tenant"
  type        = bool
  default     = true
}

variable "db_engine" {
  description = "Database engine (postgres, mysql)"
  type        = string
  default     = "postgres"
}

variable "db_engine_version" {
  description = "Database engine version"
  type        = string
  default     = "15.4"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  description = "Allocated storage in GB"
  type        = number
  default     = 20
}

variable "db_password" {
  description = "Database password (auto-generated if empty)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "db_backup_retention" {
  description = "Backup retention period in days"
  type        = number
  default     = 7
}

variable "rds_monitoring_role_arn" {
  description = "ARN of IAM role for RDS enhanced monitoring"
  type        = string
  default     = ""
}

# Cache configuration
variable "cache_node_type" {
  description = "ElastiCache node type"
  type        = string
  default     = "cache.t3.micro"
}

variable "cache_clusters" {
  description = "Number of cache clusters"
  type        = number
  default     = 1
}

# Security settings
variable "security_profile" {
  description = "Pod security profile (restricted, baseline, privileged)"
  type        = string
  default     = "restricted"
}

variable "enable_kms" {
  description = "Enable KMS encryption"
  type        = bool
  default     = true
}

variable "enable_istio" {
  description = "Enable Istio service mesh"
  type        = bool
  default     = false
}

variable "allow_external_ingress" {
  description = "Allow external ingress traffic"
  type        = bool
  default     = true
}

variable "ingress_namespace" {
  description = "Namespace where ingress controller runs"
  type        = string
  default     = "ingress-nginx"
}

# Infrastructure options
variable "create_dedicated_alb" {
  description = "Create dedicated ALB for tenant"
  type        = bool
  default     = false
}

variable "domain_name" {
  description = "Domain name for tenant"
  type        = string
  default     = "dev.saas-platform.example.com"
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
}

variable "sns_topic_arn" {
  description = "SNS topic ARN for alarms"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Additional tags to apply to resources"
  type        = map(string)
  default     = {}
}
