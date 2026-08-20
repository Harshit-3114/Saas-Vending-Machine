# Outputs for Tenant VPC Module

output "vpc_id" {
  description = "ID of the tenant VPC"
  value       = aws_vpc.tenant.id
}

output "vpc_cidr" {
  description = "CIDR block of the tenant VPC"
  value       = aws_vpc.tenant.cidr_block
}

output "vpc_arn" {
  description = "ARN of the tenant VPC"
  value       = aws_vpc.tenant.arn
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "public_subnet_cidrs" {
  description = "List of public subnet CIDR blocks"
  value       = aws_subnet.public[*].cidr_block
}

output "private_subnet_cidrs" {
  description = "List of private subnet CIDR blocks"
  value       = aws_subnet.private[*].cidr_block
}

output "nat_gateway_ids" {
  description = "List of NAT gateway IDs"
  value       = var.enable_nat_gateway ? aws_nat_gateway.tenant[*].id : []
}

output "nat_gateway_public_ips" {
  description = "List of NAT gateway public IPs"
  value       = var.enable_nat_gateway ? aws_eip.nat[*].public_ip : []
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.tenant.id
}

output "security_group_id" {
  description = "ID of the tenant security group"
  value       = aws_security_group.tenant.id
}

output "security_group_arn" {
  description = "ARN of the tenant security group"
  value       = aws_security_group.tenant.arn
}

output "availability_zones" {
  description = "List of availability zones used"
  value       = data.aws_availability_zones.available.names
}

output "flow_logs_log_group_name" {
  description = "Name of the CloudWatch log group for VPC flow logs"
  value       = var.enable_flow_logs ? aws_cloudwatch_log_group.flow_logs[0].name : null
}

output "peering_connection_id" {
  description = "ID of the VPC peering connection with EKS VPC"
  value       = var.eks_vpc_id != "" ? aws_vpc_peering_connection.eks[0].id : null
}

output "network_acl_id" {
  description = "ID of the Network ACL"
  value       = aws_network_acl.tenant.id
}
