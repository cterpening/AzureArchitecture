variable "project_name" {
  description = "Project identifier used in all resource names (lowercase, max 10 chars)"
  type        = string

  validation {
    condition     = length(var.project_name) <= 10 && can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must be 10 characters or less, lowercase letters, numbers, and hyphens only."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus2"
}

variable "tags" {
  description = "Additional tags merged with CAF defaults"
  type        = map(string)
  default     = {}
}

# Storage
variable "storage_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.storage_replication_type)
    error_message = "storage_replication_type must be a valid Azure Storage replication type."
  }
}

# Container Registry
variable "acr_sku" {
  description = "Azure Container Registry SKU"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.acr_sku)
    error_message = "acr_sku must be Basic, Standard, or Premium."
  }
}

# Compute Cluster
variable "compute_cluster_vm_size" {
  description = "VM size for the training compute cluster"
  type        = string
  default     = "Standard_DS3_v2"
}

variable "compute_cluster_vm_priority" {
  description = "VM priority for the compute cluster (Dedicated or LowPriority)"
  type        = string
  default     = "Dedicated"

  validation {
    condition     = contains(["Dedicated", "LowPriority"], var.compute_cluster_vm_priority)
    error_message = "compute_cluster_vm_priority must be Dedicated or LowPriority."
  }
}

variable "compute_cluster_min_nodes" {
  description = "Minimum number of nodes in the compute cluster (0 allows scale-to-zero)"
  type        = number
  default     = 0

  validation {
    condition     = var.compute_cluster_min_nodes >= 0 && var.compute_cluster_min_nodes <= 4
    error_message = "compute_cluster_min_nodes must be between 0 and 4."
  }
}

variable "compute_cluster_max_nodes" {
  description = "Maximum number of nodes in the compute cluster"
  type        = number
  default     = 4

  validation {
    condition     = var.compute_cluster_max_nodes >= 1 && var.compute_cluster_max_nodes <= 100
    error_message = "compute_cluster_max_nodes must be between 1 and 100."
  }
}

# Compute Instance (interactive dev)
variable "enable_compute_instance" {
  description = "Deploy an AML compute instance for interactive development"
  type        = bool
  default     = false
}

variable "compute_instance_vm_size" {
  description = "VM size for the compute instance"
  type        = string
  default     = "Standard_DS3_v2"
}

# Monitoring
variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
