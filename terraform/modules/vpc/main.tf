# Tenant VPC Module
# Creates an isolated VPC for each tenant with proper networking

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Data source for available AZs
data "aws_availability_zones" "available" {
  state = "available"
}

# VPC for the tenant
resource "aws_vpc" "tenant" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-vpc"
      "kubernetes.io/role/elb" = "1"
    }
  )
}

# Internet Gateway
resource "aws_internet_gateway" "tenant" {
  vpc_id = aws_vpc.tenant.id

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-igw"
    }
  )
}

# Public Subnets
resource "aws_subnet" "public" {
  count = var.az_count

  vpc_id                  = aws_vpc.tenant.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-public-${count.index + 1}"
      "kubernetes.io/role/elb" = "1"
      "kubernetes.io/cluster/${var.cluster_name}" = "shared"
      Type = "public"
    }
  )
}

# Private Subnets
resource "aws_subnet" "private" {
  count = var.az_count

  vpc_id            = aws_vpc.tenant.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 100)
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-private-${count.index + 1}"
      "kubernetes.io/role/internal-elb" = "1"
      "kubernetes.io/cluster/${var.cluster_name}" = "shared"
      Type = "private"
    }
  )
}

# Elastic IPs for NAT Gateways
resource "aws_eip" "nat" {
  count = var.enable_nat_gateway ? var.az_count : 0

  domain = "vpc"

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-nat-eip-${count.index + 1}"
    }
  )

  depends_on = [aws_internet_gateway.tenant]
}

# NAT Gateways
resource "aws_nat_gateway" "tenant" {
  count = var.enable_nat_gateway ? var.az_count : 0

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-nat-gw-${count.index + 1}"
    }
  )

  depends_on = [aws_internet_gateway.tenant]
}

# Public Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.tenant.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.tenant.id
  }

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-public-rt"
    }
  )
}

# Public Route Table Associations
resource "aws_route_table_association" "public" {
  count = var.az_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Private Route Tables
resource "aws_route_table" "private" {
  count = var.az_count

  vpc_id = aws_vpc.tenant.id

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-private-rt-${count.index + 1}"
    }
  )
}

# Private Routes (via NAT Gateway)
resource "aws_route" "private_nat" {
  count = var.enable_nat_gateway ? var.az_count : 0

  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.tenant[count.index].id
}

# Private Route Table Associations
resource "aws_route_table_association" "private" {
  count = var.az_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# VPC Flow Logs
resource "aws_flow_log" "tenant" {
  count = var.enable_flow_logs ? 1 : 0

  vpc_id                   = aws_vpc.tenant.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_logs[0].arn
  iam_role_arn             = aws_iam_role.flow_logs[0].arn
  max_aggregation_interval = 60

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-flow-logs"
    }
  )
}

# CloudWatch Log Group for Flow Logs
resource "aws_cloudwatch_log_group" "flow_logs" {
  count = var.enable_flow_logs ? 1 : 0

  name              = "/aws/vpc/tenant-${var.tenant_name}-flow-logs"
  retention_in_days = var.flow_logs_retention_days

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-flow-logs"
    }
  )
}

# IAM Role for Flow Logs
resource "aws_iam_role" "flow_logs" {
  count = var.enable_flow_logs ? 1 : 0

  name = "tenant-${var.tenant_name}-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-flow-logs-role"
    }
  )
}

# IAM Policy for Flow Logs
resource "aws_iam_role_policy" "flow_logs" {
  count = var.enable_flow_logs ? 1 : 0

  name = "tenant-${var.tenant_name}-flow-logs-policy"
  role = aws_iam_role.flow_logs[0].id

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
        Resource = "*"
      }
    ]
  })
}

# Security Group for tenant resources
resource "aws_security_group" "tenant" {
  name_prefix = "tenant-${var.tenant_name}-"
  vpc_id      = aws_vpc.tenant.id
  description = "Security group for tenant ${var.tenant_name}"

  dynamic "ingress" {
    for_each = var.security_group_ingress_rules
    content {
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
      description = ingress.value.description
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-sg"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# VPC Peering with main EKS VPC (if provided)
resource "aws_vpc_peering_connection" "eks" {
  count = var.eks_vpc_id != "" ? 1 : 0

  vpc_id        = aws_vpc.tenant.id
  peer_vpc_id   = var.eks_vpc_id
  auto_accept   = true

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-eks-peering"
    }
  )
}

# Route for peering connection in tenant VPC
resource "aws_route" "tenant_to_eks" {
  count = var.eks_vpc_id != "" ? 1 : 0

  route_table_id            = aws_route_table.private[0].id
  destination_cidr_block    = var.eks_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.eks[0].id
}

# Network ACL for additional security
resource "aws_network_acl" "tenant" {
  vpc_id     = aws_vpc.tenant.id
  subnet_ids = concat(aws_subnet.public[*].id, aws_subnet.private[*].id)

  # Allow all inbound traffic (security groups provide fine-grained control)
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Allow all outbound traffic
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(
    var.tags,
    {
      Name = "tenant-${var.tenant_name}-nacl"
    }
  )
}
