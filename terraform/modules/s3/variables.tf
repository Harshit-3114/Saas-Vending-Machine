# Variables for Tenant S3 Module

variable "tenant_name" {
  description = "Name of the tenant"
  type        = string
}

variable "tenant_id" {
  description = "Unique ID of the tenant"
  type        = string
}

variable "s3_bucket_name" {
  description = "Name of the S3 bucket (auto-generated if empty)"
  type        = string
  default     = ""
}

variable "tenant_iam_role_arn" {
  description = "ARN of the tenant IAM role for bucket policy"
  type        = string
}

variable "enable_versioning" {
  description = "Enable S3 bucket versioning"
  type        = bool
  default     = true
}

variable "enable_lifecycle_rules" {
  description = "Enable S3 lifecycle rules"
  type        = bool
  default     = true
}

variable "transition_to_ia_days" {
  description = "Days before transitioning to STANDARD_IA"
  type        = number
  default     = 90
}

variable "transition_to_glacier_days" {
  description = "Days before transitioning to GLACIER"
  type        = number
  default     = 365
}

variable "noncurrent_version_expiration_days" {
  description = "Days to retain noncurrent versions"
  type        = number
  default     = 30
}

variable "enable_object_lock" {
  description = "Enable S3 Object Lock for compliance"
  type        = bool
  default     = false
}

variable "object_lock_mode" {
  description = "Object lock mode (GOVERNANCE or COMPLIANCE)"
  type        = string
  default     = "GOVERNANCE"

  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.object_lock_mode)
    error_message = "object_lock_mode must be either GOVERNANCE or COMPLIANCE."
  }
}

variable "object_lock_retention_days" {
  description = "Number of days for object lock retention"
  type        = number
  default     = 30
}

variable "kms_key_arn" {
  description = "ARN of KMS key for encryption (uses SSE-S3 if empty)"
  type        = string
  default     = ""
}

variable "cors_allowed_origins" {
  description = "List of allowed CORS origins"
  type        = list(string)
  default     = ["*"]
}

variable "logging_bucket" {
  description = "S3 bucket for access logs (empty to disable)"
  type        = string
  default     = ""
}

variable "enable_intelligent_tiering" {
  description = "Enable S3 Intelligent-Tiering"
  type        = bool
  default     = false
}

variable "enable_notifications" {
  description = "Enable S3 event notifications"
  type        = bool
  default     = false
}

variable "sns_topic_arn" {
  description = "SNS topic ARN for S3 notifications"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
