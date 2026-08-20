# Tenant IAM Module
# Creates tenant-specific IAM roles and policies for secure access

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# IAM Role for tenant application
resource "aws_iam_role" "tenant_app" {
  name = "tenant-${var.tenant_name}-app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Federated = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/${var.eks_oidc_provider}"
        }
        Condition = {
          StringEquals = {
            "${var.eks_oidc_provider}:sub" = "system:serviceaccount:${var.tenant_name}:${var.tenant_name}-sa"
          }
        }
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-app-role"
    }
  )
}

# IAM Policy for S3 access
resource "aws_iam_policy" "tenant_s3" {
  name        = "tenant-${var.tenant_name}-s3-policy"
  description = "S3 access policy for tenant ${var.tenant_name}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
          "s3:GetBucketVersioning"
        ]
        Resource = [
          "arn:aws:s3:::${var.s3_bucket_name}"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:PutObjectAcl",
          "s3:GetObjectAcl"
        ]
        Resource = [
          "arn:aws:s3:::${var.s3_bucket_name}/*"
        ]
      }
    ]
  })

  tags = var.tags
}

# IAM Policy for CloudWatch Logs
resource "aws_iam_policy" "tenant_cloudwatch" {
  name        = "tenant-${var.tenant_name}-cloudwatch-policy"
  description = "CloudWatch Logs policy for tenant ${var.tenant_name}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = [
          "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/tenant/${var.tenant_name}/*"
        ]
      }
    ]
  })

  tags = var.tags
}

# IAM Policy for Secrets Manager
resource "aws_iam_policy" "tenant_secrets" {
  name        = "tenant-${var.tenant_name}-secrets-policy"
  description = "Secrets Manager policy for tenant ${var.tenant_name}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = [
          "arn:aws:secretsmanager:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:secret:tenant/${var.tenant_name}/*"
        ]
      }
    ]
  })

  tags = var.tags
}

# IAM Policy for KMS (if encryption is enabled)
resource "aws_iam_policy" "tenant_kms" {
  count = var.enable_kms ? 1 : 0

  name        = "tenant-${var.tenant_name}-kms-policy"
  description = "KMS policy for tenant ${var.tenant_name}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:DescribeKey"
        ]
        Resource = [
          aws_kms_key.tenant[0].arn
        ]
      }
    ]
  })

  tags = var.tags
}

# Attach policies to the tenant app role
resource "aws_iam_role_policy_attachment" "tenant_s3" {
  role       = aws_iam_role.tenant_app.name
  policy_arn = aws_iam_policy.tenant_s3.arn
}

resource "aws_iam_role_policy_attachment" "tenant_cloudwatch" {
  role       = aws_iam_role.tenant_app.name
  policy_arn = aws_iam_policy.tenant_cloudwatch.arn
}

resource "aws_iam_role_policy_attachment" "tenant_secrets" {
  role       = aws_iam_role.tenant_app.name
  policy_arn = aws_iam_policy.tenant_secrets.arn
}

resource "aws_iam_role_policy_attachment" "tenant_kms" {
  count = var.enable_kms ? 1 : 0

  role       = aws_iam_role.tenant_app.name
  policy_arn = aws_iam_policy.tenant_kms[0].arn
}

# IAM Role for database access (RDS)
resource "aws_iam_role" "tenant_db" {
  name = "tenant-${var.tenant_name}-db-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "rds.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-db-role"
    }
  )
}

# IAM Policy for RDS
resource "aws_iam_policy" "tenant_rds" {
  name        = "tenant-${var.tenant_name}-rds-policy"
  description = "RDS policy for tenant ${var.tenant_name}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:DescribeDBClusters"
        ]
        Resource = "*"
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "tenant_rds" {
  role       = aws_iam_role.tenant_db.name
  policy_arn = aws_iam_policy.tenant_rds.arn
}

# IAM Instance Profile for EC2 (if needed)
resource "aws_iam_instance_profile" "tenant" {
  count = var.create_instance_profile ? 1 : 0

  name = "tenant-${var.tenant_name}-profile"
  role = aws_iam_role.tenant_app.name

  tags = var.tags
}

# KMS Key for tenant encryption
resource "aws_kms_key" "tenant" {
  count = var.enable_kms ? 1 : 0

  description             = "KMS key for tenant ${var.tenant_name}"
  deletion_window_in_days = var.kms_deletion_window
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow tenant app role"
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.tenant_app.arn
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-key"
    }
  )
}

resource "aws_kms_alias" "tenant" {
  count = var.enable_kms ? 1 : 0

  name          = "alias/tenant-${var.tenant_name}"
  target_key_id = aws_kms_key.tenant[0].key_id
}

# Data sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
