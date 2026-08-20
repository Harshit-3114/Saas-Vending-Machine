# Variables for Tenant Namespace Module

variable "tenant_name" {
  description = "Name of the tenant"
  type        = string
}

variable "tenant_id" {
  description = "Unique ID of the tenant"
  type        = string
}

variable "tenant_tier" {
  description = "Tenant tier (basic, standard, premium)"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["basic", "standard", "premium"], var.tenant_tier)
    error_message = "Tenant tier must be basic, standard, or premium."
  }
}

variable "tenant_iam_role_arn" {
  description = "ARN of the tenant IAM role for IRSA"
  type        = string
}

variable "security_profile" {
  description = "Pod security profile (restricted, baseline, privileged)"
  type        = string
  default     = "restricted"
}

variable "enable_istio" {
  description = "Enable Istio service mesh injection"
  type        = bool
  default     = false
}

variable "allow_external_ingress" {
  description = "Allow external ingress traffic"
  type        = bool
  default     = true
}

variable "ingress_namespace" {
  description = "Namespace where ingress controller is running"
  type        = string
  default     = "ingress-nginx"
}

variable "resource_quota" {
  description = "Resource quotas per tenant tier"
  type = map(object({
    requests_cpu         = string
    requests_memory      = string
    limits_cpu           = string
    limits_memory        = string
    pods                 = number
    services             = number
    pvcs                 = number
    configmaps           = number
    secrets              = number
    replicationcontrollers = number
    loadbalancers        = number
    nodeports            = number
  }))

  default = {
    basic = {
      requests_cpu         = "1"
      requests_memory      = "2Gi"
      limits_cpu           = "2"
      limits_memory        = "4Gi"
      pods                 = 10
      services             = 5
      pvcs                 = 5
      configmaps           = 10
      secrets              = 10
      replicationcontrollers = 5
      loadbalancers        = 1
      nodeports            = 2
    }
    standard = {
      requests_cpu         = "4"
      requests_memory      = "8Gi"
      limits_cpu           = "8"
      limits_memory        = "16Gi"
      pods                 = 50
      services             = 20
      pvcs                 = 20
      configmaps           = 50
      secrets              = 50
      replicationcontrollers = 20
      loadbalancers        = 5
      nodeports            = 5
    }
    premium = {
      requests_cpu         = "16"
      requests_memory      = "32Gi"
      limits_cpu           = "32"
      limits_memory        = "64Gi"
      pods                 = 200
      services             = 100
      pvcs                 = 100
      configmaps           = 200
      secrets              = 200
      replicationcontrollers = 100
      loadbalancers        = 20
      nodeports            = 20
    }
  }
}

variable "limit_range" {
  description = "Limit range configuration per tenant tier"
  type = map(object({
    default_cpu           = string
    default_memory        = string
    default_request_cpu   = string
    default_request_memory = string
    max_cpu               = string
    max_memory            = string
  }))

  default = {
    basic = {
      default_cpu           = "500m"
      default_memory        = "512Mi"
      default_request_cpu   = "100m"
      default_request_memory = "128Mi"
      max_cpu               = "1"
      max_memory            = "2Gi"
    }
    standard = {
      default_cpu           = "1"
      default_memory        = "1Gi"
      default_request_cpu   = "200m"
      default_request_memory = "256Mi"
      max_cpu               = "4"
      max_memory            = "8Gi"
    }
    premium = {
      default_cpu           = "2"
      default_memory        = "4Gi"
      default_request_cpu   = "500m"
      default_request_memory = "1Gi"
      max_cpu               = "16"
      max_memory            = "32Gi"
    }
  }
}

variable "pdb_min_available" {
  description = "Minimum available pods for Pod Disruption Budget per tier"
  type        = map(number)
  default = {
    basic    = 1
    standard = 2
    premium  = 3
  }
}

variable "hpa_config" {
  description = "Horizontal Pod Autoscaler configuration per tier"
  type = map(object({
    min_replicas              = number
    max_replicas              = number
    target_cpu_utilization    = number
    target_memory_utilization = number
  }))

  default = {
    basic = {
      min_replicas              = 1
      max_replicas              = 3
      target_cpu_utilization    = 80
      target_memory_utilization = 80
    }
    standard = {
      min_replicas              = 2
      max_replicas              = 10
      target_cpu_utilization    = 70
      target_memory_utilization = 70
    }
    premium = {
      min_replicas              = 3
      max_replicas              = 50
      target_cpu_utilization    = 60
      target_memory_utilization = 60
    }
  }
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
