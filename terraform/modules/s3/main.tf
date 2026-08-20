# Tenant S3 Module
# Creates a dedicated S3 bucket for each tenant with proper security and lifecycle policies

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Generate a unique bucket name
locals {
  bucket_name = var.s3_bucket_name != "" ? var.s3_bucket_name : "saas-tenant-${var.tenant_name}-${var.tenant_id}"
}

# S3 Bucket for tenant
resource "aws_s3_bucket" "tenant" {
  bucket = local.bucket_name

  tags = merge(
    var.tags,
    {
      Name = local.bucket_name
    }
  )
}

# Bucket ownership controls
resource "aws_s3_bucket_ownership_controls" "tenant" {
  bucket = aws_s3_bucket.tenant.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Block public access
resource "aws_s3_bucket_public_access_block" "tenant" {
  bucket = aws_s3_bucket.tenant.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Bucket versioning
resource "aws_s3_bucket_versioning" "tenant" {
  bucket = aws_s3_bucket.tenant.id

  versioning_configuration {
    status = var.enable_versioning ? "Enabled" : "Disabled"
  }
}

# Server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "tenant" {
  bucket = aws_s3_bucket.tenant.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.kms_key_arn != "" ? "aws:kms" : "AES256"
      kms_master_key_id = var.kms_key_arn != "" ? var.kms_key_arn : null
    }
    bucket_key_enabled = true
  }
}

# Bucket policy
resource "aws_s3_bucket_policy" "tenant" {
  bucket = aws_s3_bucket.tenant.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceHTTPS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.tenant.arn,
          "${aws_s3_bucket.tenant.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
      {
        Sid    = "AllowTenantRoleAccess"
        Effect = "Allow"
        Principal = {
          AWS = var.tenant_iam_role_arn
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
          "s3:GetBucketVersioning",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:PutObjectAcl",
          "s3:GetObjectAcl"
        ]
        Resource = [
          aws_s3_bucket.tenant.arn,
          "${aws_s3_bucket.tenant.arn}/*"
        ]
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.tenant]
}

# Lifecycle rules
resource "aws_s3_bucket_lifecycle_configuration" "tenant" {
  bucket = aws_s3_bucket.tenant.id

  rule {
    id     = "transition-to-ia"
    status = var.enable_lifecycle_rules ? "Enabled" : "Disabled"

    transition {
      days          = var.transition_to_ia_days
      storage_class = "STANDARD_IA"
    }
  }

  rule {
    id     = "transition-to-glacier"
    status = var.enable_lifecycle_rules ? "Enabled" : "Disabled"

    transition {
      days          = var.transition_to_glacier_days
      storage_class = "GLACIER"
    }
  }

  rule {
    id     = "expire-old-versions"
    status = var.enable_lifecycle_rules ? "Enabled" : "Disabled"

    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_version_expiration_days
    }
  }

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  dynamic "rule" {
    for_each = var.enable_object_lock ? [1] : []
    content {
      id     = "retention-policy"
      status = "Enabled"

      expiration {
        days = var.object_lock_retention_days
      }
    }
  }
}

# Object Lock (for compliance)
resource "aws_s3_bucket_object_lock_configuration" "tenant" {
  count = var.enable_object_lock ? 1 : 0

  bucket = aws_s3_bucket.tenant.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }
}

# CORS configuration
resource "aws_s3_bucket_cors_configuration" "tenant" {
  bucket = aws_s3_bucket.tenant.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["GET", "PUT", "POST", "DELETE", "HEAD"]
    allowed_origins = var.cors_allowed_origins
    expose_headers  = ["ETag", "x-amz-server-side-encryption"]
    max_age_seconds = 3000
  }
}

# Logging (optional)
resource "aws_s3_bucket_logging" "tenant" {
  count = var.logging_bucket != "" ? 1 : 0

  bucket = aws_s3_bucket.tenant.id

  target_bucket = var.logging_bucket
  target_prefix = "logs/${var.tenant_name}/"
}

# Intelligent Tiering (optional)
resource "aws_s3_bucket_intelligent_tiering_configuration" "tenant" {
  count = var.enable_intelligent_tiering ? 1 : 0

  bucket = aws_s3_bucket.tenant.id
  name   = "TenantIntelligentTiering"

  tiering {
    access_tier = "ARCHIVE_ACCESS"
    days        = 90
  }

  tiering {
    access_tier = "DEEP_ARCHIVE_ACCESS"
    days        = 180
  }
}

# Notification configuration (optional)
resource "aws_s3_bucket_notification" "tenant" {
  count = var.enable_notifications && var.sns_topic_arn != "" ? 1 : 0

  bucket = aws_s3_bucket.tenant.id

  topic {
    topic_arn     = var.sns_topic_arn
    events        = ["s3:ObjectCreated:*", "s3:ObjectRemoved:*"]
    filter_suffix = ".csv"
  }
}
