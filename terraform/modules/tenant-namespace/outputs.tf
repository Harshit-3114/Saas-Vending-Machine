# Outputs for Tenant Namespace Module

output "namespace_name" {
  description = "Name of the tenant namespace"
  value       = kubernetes_namespace.tenant.metadata[0].name
}

output "namespace_labels" {
  description = "Labels applied to the namespace"
  value       = kubernetes_namespace.tenant.metadata[0].labels
}

output "service_account_name" {
  description = "Name of the tenant service account"
  value       = kubernetes_service_account.tenant.metadata[0].name
}

output "service_account_namespace" {
  description = "Namespace of the tenant service account"
  value       = kubernetes_service_account.tenant.metadata[0].namespace
}

output "resource_quota_name" {
  description = "Name of the resource quota"
  value       = kubernetes_resource_quota.tenant.metadata[0].name
}

output "role_name" {
  description = "Name of the tenant role"
  value       = kubernetes_role.tenant.metadata[0].name
}

output "hpa_name" {
  description = "Name of the Horizontal Pod Autoscaler"
  value       = kubernetes_horizontal_pod_autoscaler.tenant.metadata[0].name
}

output "pdb_name" {
  description = "Name of the Pod Disruption Budget"
  value       = kubernetes_pod_disruption_budget.tenant.metadata[0].name
}
