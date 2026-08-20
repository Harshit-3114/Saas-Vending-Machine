# Tenant Namespace Module
# Creates an isolated Kubernetes namespace within the central EKS cluster

terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Kubernetes Namespace
resource "kubernetes_namespace" "tenant" {
  metadata {
    name = var.tenant_name

    labels = merge(
      var.tags,
      {
        "tenant"                      = var.tenant_name
        "tenant-id"                   = var.tenant_id
        "managed-by"                  = "vending-machine"
        "istio-injection"             = var.enable_istio ? "enabled" : "disabled"
        "pod-security.kubernetes.io/enforce" = var.security_profile
      }
    )

    annotations = {
      "tenant/description" = "Namespace for tenant ${var.tenant_name}"
      "tenant/created-at" = timestamp()
      "tenant/tier"       = var.tenant_tier
    }
  }
}

# Resource Quotas (based on tenant tier)
resource "kubernetes_resource_quota" "tenant" {
  metadata {
    name      = "${var.tenant_name}-quota"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  spec {
    hard = {
      "requests.cpu"               = var.resource_quota[var.tenant_tier].requests_cpu
      "requests.memory"            = var.resource_quota[var.tenant_tier].requests_memory
      "limits.cpu"                 = var.resource_quota[var.tenant_tier].limits_cpu
      "limits.memory"              = var.resource_quota[var.tenant_tier].limits_memory
      "pods"                       = var.resource_quota[var.tenant_tier].pods
      "services"                   = var.resource_quota[var.tenant_tier].services
      "persistentvolumeclaims"     = var.resource_quota[var.tenant_tier].pvcs
      "configmaps"                 = var.resource_quota[var.tenant_tier].configmaps
      "secrets"                    = var.resource_quota[var.tenant_tier].secrets
      "replicationcontrollers"     = var.resource_quota[var.tenant_tier].replicationcontrollers
      "services.loadbalancers"     = var.resource_quota[var.tenant_tier].loadbalancers
      "services.nodeports"         = var.resource_quota[var.tenant_tier].nodeports
    }
  }
}

# Limit Range for default resource constraints
resource "kubernetes_limit_range" "tenant" {
  metadata {
    name      = "${var.tenant_name}-limits"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  spec {
    limit {
      type = "Container"

      default = {
        cpu    = var.limit_range[var.tenant_tier].default_cpu
        memory = var.limit_range[var.tenant_tier].default_memory
      }

      default_request = {
        cpu    = var.limit_range[var.tenant_tier].default_request_cpu
        memory = var.limit_range[var.tenant_tier].default_request_memory
      }

      max = {
        cpu    = var.limit_range[var.tenant_tier].max_cpu
        memory = var.limit_range[var.tenant_tier].max_memory
      }

      min = {
        cpu    = "10m"
        memory = "64Mi"
      }
    }
  }
}

# Network Policy - Default Deny All Ingress
resource "kubernetes_network_policy" "tenant_default_deny" {
  metadata {
    name      = "${var.tenant_name}-default-deny-ingress"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  spec {
    pod_selector {}

    policy_types = ["Ingress"]
  }
}

# Network Policy - Allow same-namespace traffic
resource "kubernetes_network_policy" "tenant_allow_same_namespace" {
  metadata {
    name      = "${var.tenant_name}-allow-same-namespace"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  spec {
    pod_selector {}

    ingress {
      from {
        pod_selector {}
      }
    }

    policy_types = ["Ingress"]
  }
}

# Network Policy - Allow ingress from ingress controller
resource "kubernetes_network_policy" "tenant_allow_ingress" {
  count = var.allow_external_ingress ? 1 : 0

  metadata {
    name      = "${var.tenant_name}-allow-ingress"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  spec {
    pod_selector {
      match_labels = {
        app = "${var.tenant_name}-app"
      }
    }

    ingress {
      from {
        namespace_selector {
          match_labels = {
            name = var.ingress_namespace
          }
        }
      }
    }

    policy_types = ["Ingress"]
  }
}

# Service Account for tenant
resource "kubernetes_service_account" "tenant" {
  metadata {
    name      = "${var.tenant_name}-sa"
    namespace = kubernetes_namespace.tenant.metadata[0].name

    labels = {
      "tenant" = var.tenant_name
    }

    annotations = {
      "eks.amazonaws.com/role-arn" = var.tenant_iam_role_arn
    }
  }

  automount_service_account_token = true
}

# Role for tenant service account
resource "kubernetes_role" "tenant" {
  metadata {
    name      = "${var.tenant_name}-role"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  rule {
    api_groups = [""]
    resources  = ["pods", "services", "configmaps", "secrets", "persistentvolumeclaims"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }

  rule {
    api_groups = ["apps"]
    resources  = ["deployments", "replicasets", "statefulsets"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }

  rule {
    api_groups = ["networking.k8s.io"]
    resources  = ["ingresses"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }
}

# Role Binding
resource "kubernetes_role_binding" "tenant" {
  metadata {
    name      = "${var.tenant_name}-role-binding"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.tenant.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.tenant.metadata[0].name
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }
}

# Pod Disruption Budget
resource "kubernetes_pod_disruption_budget" "tenant" {
  metadata {
    name      = "${var.tenant_name}-pdb"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  spec {
    min_available = var.pdb_min_available[var.tenant_tier]

    selector {
      match_labels = {
        tenant = var.tenant_name
      }
    }
  }
}

# Horizontal Pod Autoscaler
resource "kubernetes_horizontal_pod_autoscaler" "tenant" {
  metadata {
    name      = "${var.tenant_name}-hpa"
    namespace = kubernetes_namespace.tenant.metadata[0].name
  }

  spec {
    min_replicas = var.hpa_config[var.tenant_tier].min_replicas
    max_replicas = var.hpa_config[var.tenant_tier].max_replicas

    scale_target_ref {
      api_version = "apps/v1"
      kind        = "Deployment"
      name        = "${var.tenant_name}-app"
    }

    metric {
      type = "Resource"
      resource {
        name = "cpu"
        target {
          type                = "Utilization"
          average_utilization = var.hpa_config[var.tenant_tier].target_cpu_utilization
        }
      }
    }

    metric {
      type = "Resource"
      resource {
        name = "memory"
        target {
          type                = "Utilization"
          average_utilization = var.hpa_config[var.tenant_tier].target_memory_utilization
        }
      }
    }

    behavior {
      scale_down {
        stabilization_window_seconds = 300
        policy {
          type           = "Percent"
          value          = 10
          period_seconds = 60
        }
      }
      scale_up {
        stabilization_window_seconds = 0
        policy {
          type           = "Percent"
          value          = 100
          period_seconds = 15
        }
        policy {
          type           = "Pods"
          value          = 4
          period_seconds = 15
        }
        select_policy = "Max"
      }
    }
  }
}
