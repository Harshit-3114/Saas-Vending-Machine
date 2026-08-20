# Variables for Tenant EKS Module

variable "tenant_name" {
  description = "Name of the tenant"
  type        = string
}

variable "tenant_id" {
  description = "Unique ID of the tenant"
  type        = string
}

variable "environment" {
  description = "Environment (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "vpc_id" {
  description = "ID of the tenant VPC"
  type        = string
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs"
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs"
  type        = list(string)
  default     = []
}

variable "eks_security_group_id" {
  description = "Security group ID of the EKS cluster"
  type        = string
}

variable "bastion_cidr" {
  description = "CIDR block of the bastion host"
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
  default     = "db.t3.medium"
}

variable "db_allocated_storage" {
  description = "Allocated storage in GB"
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = ""
}

variable "db_username" {
  description = "Database username"
  type        = string
  default     = ""
}

variable "db_password" {
  description = "Database password"
  type        = string
  sensitive   = true
  default     = ""
}

variable "db_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "db_backup_retention" {
  description = "Backup retention period in days"
  type        = number
  default     = 7
}

variable "db_enable_performance_insights" {
  description = "Enable RDS Performance Insights"
  type        = bool
  default     = true
}

variable "rds_monitoring_role_arn" {
  description = "ARN of IAM role for RDS enhanced monitoring"
  type        = string
  default     = ""
}

# Cache configuration
variable "create_cache" {
  description = "Create ElastiCache for tenant"
  type        = bool
  default     = false
}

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

variable "cache_port" {
  description = "Cache port"
  type        = number
  default     = 6379
}

# ALB configuration
variable "create_dedicated_alb" {
  description = "Create dedicated ALB for tenant"
  type        = bool
  default     = false
}

variable "alb_security_group_id" {
  description = "Security group ID for ALB"
  type        = string
  default     = ""
}

variable "alb_logs_bucket" {
  description = "S3 bucket for ALB logs"
  type        = string
  default     = ""
}

variable "alb_listener_arn" {
  description = "ARN of ALB listener"
  type        = string
  default     = ""
}

variable "alb_priority" {
  description = "Priority for ALB listener rule"
  type        = number
  default     = 100
}

variable "domain_name" {
  description = "Domain name for tenant"
  type        = string
  default     = "saas-platform.example.com"
}

# Monitoring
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
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
