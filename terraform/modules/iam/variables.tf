# Variables for Tenant IAM Module

variable "tenant_name" {
  description = "Name of the tenant"
  type        = string
}

variable "tenant_id" {
  description = "Unique ID of the tenant"
  type        = string
}

variable "s3_bucket_name" {
  description = "Name of the tenant's S3 bucket"
  type        = string
}

variable "eks_oidc_provider" {
  description = "OIDC provider URL for EKS cluster (without https://)"
  type        = string
  default     = ""
}

variable "enable_kms" {
  description = "Enable KMS encryption for tenant resources"
  type        = bool
  default     = true
}

variable "kms_deletion_window" {
  description = "Number of days before KMS key deletion"
  type        = number
  default     = 7
}

variable "create_instance_profile" {
  description = "Create IAM instance profile for EC2 instances"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
