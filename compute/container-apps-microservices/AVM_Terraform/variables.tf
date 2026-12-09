variable "project_name" {
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional resource name suffix"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Extra tags"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Owner tag"
  type        = string
  default     = "App-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Engineering"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Must be 30-730."
  }
}

variable "vnet_address_space" {
  description = "VNet address space"
  type        = string
  default     = "10.10.0.0/16"
}

variable "cae_subnet_prefix" {
  description = "Container Apps Environment subnet prefix (/23 minimum)"
  type        = string
  default     = "10.10.0.0/23"
}

variable "acr_sku" {
  description = "Azure Container Registry SKU"
  type        = string
  default     = "Basic"
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.acr_sku)
    error_message = "Must be Basic, Standard, or Premium."
  }
}

variable "enable_service_bus" {
  description = "Deploy Azure Service Bus for async messaging between services"
  type        = bool
  default     = true
}

variable "service_bus_sku" {
  description = "Service Bus namespace SKU"
  type        = string
  default     = "Standard"
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.service_bus_sku)
    error_message = "Must be Basic, Standard, or Premium."
  }
}

variable "container_apps" {
  description = "Map of Container Apps to deploy"
  type = map(object({
    image        = string
    cpu          = number
    memory       = string
    min_replicas = number
    max_replicas = number
    env_vars     = map(string)
  }))
  default = {
    frontend = {
      image        = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
      cpu          = 0.25
      memory       = "0.5Gi"
      min_replicas = 1
      max_replicas = 5
      env_vars     = {}
    }
    api = {
      image        = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
      cpu          = 0.5
      memory       = "1Gi"
      min_replicas = 1
      max_replicas = 10
      env_vars     = {}
    }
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
