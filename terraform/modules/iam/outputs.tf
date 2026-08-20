# Outputs for Tenant IAM Module

output "app_role_arn" {
  description = "ARN of the tenant application IAM role"
  value       = aws_iam_role.tenant_app.arn
}

output "app_role_name" {
  description = "Name of the tenant application IAM role"
  value       = aws_iam_role.tenant_app.name
}

output "db_role_arn" {
  description = "ARN of the tenant database IAM role"
  value       = aws_iam_role.tenant_db.arn
}

output "db_role_name" {
  description = "Name of the tenant database IAM role"
  value       = aws_iam_role.tenant_db.name
}

output "s3_policy_arn" {
  description = "ARN of the tenant S3 policy"
  value       = aws_iam_policy.tenant_s3.arn
}

output "cloudwatch_policy_arn" {
  description = "ARN of the tenant CloudWatch policy"
  value       = aws_iam_policy.tenant_cloudwatch.arn
}

output "secrets_policy_arn" {
  description = "ARN of the tenant Secrets Manager policy"
  value       = aws_iam_policy.tenant_secrets.arn
}

output "instance_profile_name" {
  description = "Name of the IAM instance profile (if created)"
  value       = var.create_instance_profile ? aws_iam_instance_profile.tenant[0].name : null
}

output "instance_profile_arn" {
  description = "ARN of the IAM instance profile (if created)"
  value       = var.create_instance_profile ? aws_iam_instance_profile.tenant[0].arn : null
}

output "kms_key_arn" {
  description = "ARN of the tenant KMS key (if enabled)"
  value       = var.enable_kms ? aws_kms_key.tenant[0].arn : null
}

output "kms_key_id" {
  description = "ID of the tenant KMS key (if enabled)"
  value       = var.enable_kms ? aws_kms_key.tenant[0].key_id : null
}

output "kms_alias_arn" {
  description = "ARN of the tenant KMS alias (if enabled)"
  value       = var.enable_kms ? aws_kms_alias.tenant[0].arn : null
}
