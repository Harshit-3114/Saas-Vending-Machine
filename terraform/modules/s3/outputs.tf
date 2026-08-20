# Outputs for Tenant S3 Module

output "bucket_id" {
  description = "ID of the tenant S3 bucket"
  value       = aws_s3_bucket.tenant.id
}

output "bucket_arn" {
  description = "ARN of the tenant S3 bucket"
  value       = aws_s3_bucket.tenant.arn
}

output "bucket_name" {
  description = "Name of the tenant S3 bucket"
  value       = aws_s3_bucket.tenant.bucket
}

output "bucket_domain_name" {
  description = "Domain name of the tenant S3 bucket"
  value       = aws_s3_bucket.tenant.bucket_domain_name
}

output "bucket_regional_domain_name" {
  description = "Regional domain name of the tenant S3 bucket"
  value       = aws_s3_bucket.tenant.bucket_regional_domain_name
}

output "bucket_versioning_status" {
  description = "Versioning status of the bucket"
  value       = aws_s3_bucket_versioning.tenant.versioning_configuration[0].status
}

output "bucket_encryption_algorithm" {
  description = "Encryption algorithm used"
  value       = aws_s3_bucket_server_side_encryption_configuration.tenant.rule[0].apply_server_side_encryption_by_default[0].sse_algorithm
}
