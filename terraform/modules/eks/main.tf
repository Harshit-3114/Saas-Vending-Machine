# EKS Module for Tenant Integration
# Configures tenant-specific EKS resources and integrates with the central cluster

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.11"
    }
  }
}

# Data sources
data "aws_eks_cluster" "main" {
  name = var.cluster_name
}

data "aws_eks_cluster_auth" "main" {
  name = var.cluster_name
}

# Configure Kubernetes provider
data "aws_region" "current" {}

# Get OIDC provider for IRSA
data "aws_iam_openid_connect_provider" "eks" {
  url = data.aws_eks_cluster.main.identity[0].oidc[0].issuer
}

# RDS Subnet Group for tenant databases
resource "aws_db_subnet_group" "tenant" {
  count = var.create_database ? 1 : 0

  name       = "tenant-${var.tenant_name}-db-subnet"
  subnet_ids = var.private_subnet_ids

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-db-subnet"
    }
  )
}

# Security Group for tenant database
resource "aws_security_group" "tenant_db" {
  count = var.create_database ? 1 : 0

  name_prefix = "tenant-${var.tenant_name}-db-"
  description = "Security group for tenant ${var.tenant_name} database"
  vpc_id      = var.vpc_id

  # Allow PostgreSQL/MySQL from EKS cluster security group
  ingress {
    from_port       = var.db_port
    to_port         = var.db_port
    protocol        = "tcp"
    security_groups = [var.eks_security_group_id]
    description     = "Database access from EKS cluster"
  }

  # Allow from bastion host
  ingress {
    from_port       = var.db_port
    to_port         = var.db_port
    protocol        = "tcp"
    cidr_blocks     = [var.bastion_cidr]
    description     = "Database access from bastion host"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-db-sg"
    }
  )
}

# RDS Instance for tenant
resource "aws_db_instance" "tenant" {
  count = var.create_database ? 1 : 0

  identifier = "tenant-${var.tenant_name}-db"

  engine         = var.db_engine
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_allocated_storage * 2
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.tenant[0].name
  vpc_security_group_ids = [aws_security_group.tenant_db[0].id]

  backup_retention_period = var.db_backup_retention
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  auto_minor_version_upgrade = true
  deletion_protection        = var.environment == "prod"
  skip_final_snapshot        = var.environment != "prod"
  final_snapshot_identifier  = var.environment == "prod" ? "tenant-${var.tenant_name}-db-final" : null

  enabled_cloudwatch_logs_exports = var.db_engine == "postgres" ? ["postgresql", "upgrade"] : ["error", "general", "slowquery"]

  performance_insights_enabled    = var.db_enable_performance_insights
  performance_insights_retention_period = var.db_enable_performance_insights ? 7 : null

  monitoring_interval = 60
  monitoring_role_arn = var.rds_monitoring_role_arn

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-db"
    }
  )
}

# Store database credentials in Secrets Manager
resource "aws_secretsmanager_secret" "db_credentials" {
  count = var.create_database ? 1 : 0

  name                    = "tenant/${var.tenant_name}/database-credentials"
  description             = "Database credentials for tenant ${var.tenant_name}"
  recovery_window_in_days = var.environment == "prod" ? 30 : 7

  tags = var.tags
}

resource "aws_secretsmanager_secret_version" "db_credentials" {
  count = var.create_database ? 1 : 0

  secret_id = aws_secretsmanager_secret.db_credentials[0].id
  secret_string = jsonencode({
    host     = aws_db_instance.tenant[0].address
    port     = aws_db_instance.tenant[0].port
    dbname   = var.db_name
    username = var.db_username
    password = var.db_password
    jdbc_url = "jdbc:${var.db_engine}://${aws_db_instance.tenant[0].address}:${aws_db_instance.tenant[0].port}/${var.db_name}"
  })
}

# ElastiCache Subnet Group (optional)
resource "aws_elasticache_subnet_group" "tenant" {
  count = var.create_cache ? 1 : 0

  name       = "tenant-${var.tenant_name}-cache"
  subnet_ids = var.private_subnet_ids
}

# ElastiCache Security Group
resource "aws_security_group" "tenant_cache" {
  count = var.create_cache ? 1 : 0

  name_prefix = "tenant-${var.tenant_name}-cache-"
  description = "Security group for tenant ${var.tenant_name} cache"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = var.cache_port
    to_port         = var.cache_port
    protocol        = "tcp"
    security_groups = [var.eks_security_group_id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-cache-sg"
    }
  )
}

# ElastiCache Redis Cluster (optional)
resource "aws_elasticache_replication_group" "tenant" {
  count = var.create_cache ? 1 : 0

  replication_group_id = "tenant-${var.tenant_name}-cache"
  description          = "Redis cache for tenant ${var.tenant_name}"

  node_type            = var.cache_node_type
  num_cache_clusters   = var.cache_clusters
  port                 = var.cache_port

  subnet_group_name  = aws_elasticache_subnet_group.tenant[0].name
  security_group_ids = [aws_security_group.tenant_cache[0].id]

  automatic_failover_enabled = var.cache_clusters > 1
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true

  snapshot_retention_limit = 7
  snapshot_window          = "05:00-06:00"

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-cache"
    }
  )
}

# Application Load Balancer (if using ALB instead of ingress)
resource "aws_lb" "tenant" {
  count = var.create_dedicated_alb ? 1 : 0

  name               = "tenant-${var.tenant_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.alb_security_group_id]
  subnets            = var.public_subnet_ids

  enable_deletion_protection = var.environment == "prod"
  enable_http2               = true

  access_logs {
    bucket  = var.alb_logs_bucket
    prefix  = "${var.tenant_name}/"
    enabled = var.alb_logs_bucket != ""
  }

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-alb"
    }
  )
}

# Target Group for tenant
resource "aws_lb_target_group" "tenant" {
  count = var.create_dedicated_alb ? 1 : 0

  name        = "tenant-${var.tenant_name}-tg"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 3
  }

  tags = var.tags

  lifecycle {
    create_before_destroy = true
  }
}

# ALB Listener Rule
resource "aws_lb_listener_rule" "tenant" {
  count = var.create_dedicated_alb ? 1 : 0

  listener_arn = var.alb_listener_arn
  priority     = var.alb_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tenant[0].arn
  }

  condition {
    host_header {
      values = ["${var.tenant_name}.${var.domain_name}"]
    }
  }
}

# CloudWatch Log Group for tenant
resource "aws_cloudwatch_log_group" "tenant" {
  name              = "/aws/eks/tenant/${var.tenant_name}"
  retention_in_days = var.log_retention_days

  tags = var.tags
}

# CloudWatch Alarms
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  alarm_name          = "tenant-${var.tenant_name}-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = "60"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors CPU utilization for tenant ${var.tenant_name}"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    Tenant = var.tenant_name
  }

  tags = var.tags
}
