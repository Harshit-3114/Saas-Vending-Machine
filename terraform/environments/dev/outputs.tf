# Outputs for Development Environment

output "tenant_name" {
  description = "Name of the tenant"
  value       = var.tenant_name
}

output "tenant_id" {
  description = "Unique ID of the tenant"
  value       = var.tenant_id
}

output "vpc_id" {
  description = "ID of the tenant VPC"
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "CIDR block of the tenant VPC"
  value       = module.vpc.vpc_cidr
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "s3_bucket_name" {
  description = "Name of the tenant S3 bucket"
  value       = module.s3.bucket_name
}

output "s3_bucket_arn" {
  description = "ARN of the tenant S3 bucket"
  value       = module.s3.bucket_arn
}

output "iam_role_arn" {
  description = "ARN of the tenant IAM role"
  value       = module.iam.app_role_arn
}

output "iam_role_name" {
  description = "Name of the tenant IAM role"
  value       = module.iam.app_role_name
}

output "kms_key_arn" {
  description = "ARN of the tenant KMS key"
  value       = module.iam.kms_key_arn
}

output "database_endpoint" {
  description = "Endpoint of the tenant database"
  value       = module.eks.database_endpoint
}

output "database_port" {
  description = "Port of the tenant database"
  value       = module.eks.database_port
}

output "database_name" {
  description = "Name of the tenant database"
  value       = module.eks.database_name
}

output "database_secret_arn" {
  description = "ARN of the Secrets Manager secret for database credentials"
  value       = module.eks.database_secret_arn
  sensitive   = true
}

output "cache_endpoint" {
  description = "Endpoint of the tenant cache"
  value       = module.eks.cache_endpoint
}

output "kubernetes_namespace" {
  description = "Name of the tenant Kubernetes namespace"
  value       = module.tenant_namespace.namespace_name
}

output "service_account_name" {
  description = "Name of the tenant service account"
  value       = module.tenant_namespace.service_account_name
}

output "application_url" {
  description = "URL of the tenant application"
  value       = "https://${var.tenant_name}.${var.domain_name}"
}

output "api_url" {
  description = "URL of the tenant API"
  value       = "https://api-${var.tenant_name}.${var.domain_name}"
}

output "oidc_provider_url" {
  description = "URL of the EKS OIDC provider"
  value       = module.eks.oidc_provider_url
}
