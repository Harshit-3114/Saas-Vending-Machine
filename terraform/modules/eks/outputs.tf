# Outputs for Tenant EKS Module

output "database_endpoint" {
  description = "Endpoint of the tenant database"
  value       = var.create_database ? aws_db_instance.tenant[0].address : null
}

output "database_port" {
  description = "Port of the tenant database"
  value       = var.create_database ? aws_db_instance.tenant[0].port : null
}

output "database_name" {
  description = "Name of the tenant database"
  value       = var.create_database ? aws_db_instance.tenant[0].db_name : null
}

output "database_arn" {
  description = "ARN of the tenant database"
  value       = var.create_database ? aws_db_instance.tenant[0].arn : null
}

output "database_secret_arn" {
  description = "ARN of the Secrets Manager secret for database credentials"
  value       = var.create_database ? aws_secretsmanager_secret.db_credentials[0].arn : null
}

output "cache_endpoint" {
  description = "Endpoint of the tenant cache"
  value       = var.create_cache ? aws_elasticache_replication_group.tenant[0].primary_endpoint_address : null
}

output "cache_port" {
  description = "Port of the tenant cache"
  value       = var.create_cache ? var.cache_port : null
}

output "alb_dns_name" {
  description = "DNS name of the tenant ALB (if created)"
  value       = var.create_dedicated_alb ? aws_lb.tenant[0].dns_name : null
}

output "alb_zone_id" {
  description = "Zone ID of the tenant ALB (if created)"
  value       = var.create_dedicated_alb ? aws_lb.tenant[0].zone_id : null
}

output "log_group_name" {
  description = "Name of the CloudWatch log group"
  value       = aws_cloudwatch_log_group.tenant.name
}

output "oidc_provider_arn" {
  description = "ARN of the EKS OIDC provider"
  value       = data.aws_iam_openid_connect_provider.eks.arn
}

output "oidc_provider_url" {
  description = "URL of the EKS OIDC provider"
  value       = data.aws_iam_openid_connect_provider.eks.url
}
