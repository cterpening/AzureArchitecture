variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner or team responsible for this workload (CAF tag)."
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (CAF tag)."
  type        = string
  default     = "CC-000"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostics, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
variable "acr_geo_replication_locations" {
  description = "Locations for ACR geo-replication"
  type        = list(string)
  default     = []
}

variable "acr_name" {
  description = "Name of the Azure Container Registry"
  type        = string
}

variable "acr_sku" {
  description = "SKU for Azure Container Registry"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.acr_sku)
    error_message = "ACR SKU must be Basic, Standard, or Premium."
  }
}

variable "admin_group_object_ids" {
  description = "Azure AD group object IDs for cluster admin access"
  type        = list(string)
  default     = []
}

variable "authorized_ip_ranges" {
  description = "Authorized IP ranges for API server access (empty list allows all)"
  type        = list(string)
  default     = []
}

variable "cluster_name" {
  description = "Name of the AKS cluster"
  type        = string
}

variable "dns_prefix" {
  description = "DNS prefix for the AKS cluster"
  type        = string
}

variable "dns_service_ip" {
  description = "IP address for Kubernetes DNS service"
  type        = string
  default     = "10.1.0.10"
}

variable "enable_acr_geo_replication" {
  description = "Enable geo-replication for ACR (requires Premium SKU)"
  type        = bool
  default     = false
}

variable "enable_auto_scaling" {
  description = "Enable auto scaling for user node pool"
  type        = bool
  default     = true
}

variable "enable_azure_policy" {
  description = "Enable Azure Policy add-on"
  type        = bool
  default     = true
}

variable "enable_azure_rbac" {
  description = "Enable Azure RBAC for Kubernetes authorization"
  type        = bool
  default     = true
}

variable "enable_key_vault_secrets_provider" {
  description = "Enable Key Vault secrets provider add-on"
  type        = bool
  default     = true
}

variable "enable_oms_agent" {
  description = "Enable OMS agent for Container Insights"
  type        = bool
  default     = true
}

variable "enable_private_cluster" {
  description = "Enable private cluster (API server not publicly accessible)"
  type        = bool
  default     = false
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = null
}

variable "load_balancer_sku" {
  description = "SKU for load balancer"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["basic", "standard"], var.load_balancer_sku)
    error_message = "Load balancer SKU must be 'basic' or 'standard'."
  }
}

variable "network_plugin" {
  description = "Network plugin to use (azure or kubenet)"
  type        = string
  default     = "azure"

  validation {
    condition     = contains(["azure", "kubenet"], var.network_plugin)
    error_message = "Network plugin must be either 'azure' or 'kubenet'."
  }
}

variable "network_policy" {
  description = "Network policy to use (azure, calico, or none)"
  type        = string
  default     = "azure"

  validation {
    condition     = contains(["azure", "calico", ""], var.network_policy)
    error_message = "Network policy must be 'azure', 'calico', or empty string for none."
  }
}

variable "outbound_type" {
  description = "Outbound routing method (loadBalancer or userDefinedRouting)"
  type        = string
  default     = "loadBalancer"

  validation {
    condition     = contains(["loadBalancer", "userDefinedRouting"], var.outbound_type)
    error_message = "Outbound type must be 'loadBalancer' or 'userDefinedRouting'."
  }
}

variable "pod_subnet_address_prefix" {
  description = "Address prefix for pod subnet"
  type        = string
  default     = "10.0.8.0/20"
}

variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "service_cidr" {
  description = "CIDR for Kubernetes services"
  type        = string
  default     = "10.1.0.0/16"
}

variable "sku_tier" {
  description = "SKU tier for AKS cluster (Free or Standard)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Free", "Standard"], var.sku_tier)
    error_message = "SKU tier must be 'Free' or 'Standard'."
  }
}

variable "system_node_count" {
  description = "Number of nodes in system node pool"
  type        = number
  default     = 3

  validation {
    condition     = var.system_node_count >= 3
    error_message = "System node pool must have at least 3 nodes for high availability."
  }
}

variable "system_node_os_disk_size_gb" {
  description = "OS disk size in GB for system nodes"
  type        = number
  default     = 128
}

variable "system_node_subnet_address_prefix" {
  description = "Address prefix for system node subnet"
  type        = string
  default     = "10.0.0.0/22"
}

variable "system_node_vm_size" {
  description = "VM size for system node pool"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Environment        = "Production"
    Workload           = "AKS-Baseline"
    ManagedBy          = "Terraform"
    Owner              = "Platform-Team"
    CostCenter         = "Engineering"
    DataClassification = "Internal"
  }
}

variable "user_node_count_max" {
  description = "Maximum number of nodes in user node pool"
  type        = number
  default     = 10

  validation {
    condition     = var.user_node_count_max >= var.user_node_count_min
    error_message = "Maximum node count must be greater than or equal to minimum node count."
  }
}

variable "user_node_count_min" {
  description = "Minimum number of nodes in user node pool"
  type        = number
  default     = 3

  validation {
    condition     = var.user_node_count_min >= 3
    error_message = "User node pool must have at least 3 nodes for high availability."
  }
}

variable "user_node_os_disk_size_gb" {
  description = "OS disk size in GB for user nodes"
  type        = number
  default     = 128
}

variable "user_node_subnet_address_prefix" {
  description = "Address prefix for user node subnet"
  type        = string
  default     = "10.0.4.0/22"
}

variable "user_node_vm_size" {
  description = "VM size for user node pool"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
