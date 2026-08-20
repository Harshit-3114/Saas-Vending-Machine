# Variables for Production Environment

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
  default     = "prod"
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
  default     = "saas-cluster-prod"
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
  default     = "db.t3.medium"
}

variable "db_allocated_storage" {
  description = "Allocated storage in GB"
  type        = number
  default     = 100
}

variable "db_password" {
  description = "Database password (auto-generated if empty)"
  type        = string
  sensitive   = true
  default     = ""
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
  default     = "cache.t3.small"
}

# Security settings
variable "enable_istio" {
  description = "Enable Istio service mesh"
  type        = bool
  default     = true
}

variable "ingress_namespace" {
  description = "Namespace where ingress controller runs"
  type        = string
  default     = "ingress-nginx"
}

# Infrastructure options
variable "domain_name" {
  description = "Domain name for tenant"
  type        = string
  default     = "saas-platform.example.com"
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
