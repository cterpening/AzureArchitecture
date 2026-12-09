variable "project_name" {
  description = "Name of the project, used as a prefix for resource names"
  type        = string

  validation {
    condition     = length(var.project_name) <= 10 && can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "Project name must be 10 characters or less and contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
  default     = "eastus"
}

variable "app_service_sku" {
  description = "SKU for the App Service Plan"
  type = object({
    tier = string
    size = string
  })
  default = {
    tier = "Basic"
    size = "B1"
  }

  validation {
    condition = contains(
      ["B1", "B2", "B3", "S1", "S2", "S3", "P1v2", "P2v2", "P3v2"],
      var.app_service_sku.size
    )
    error_message = "App Service SKU size must be a valid SKU (B1-B3, S1-S3, P1v2-P3v2)."
  }
}

variable "sql_database_sku" {
  description = "SKU for the SQL Database"
  type = object({
    name     = string
    tier     = string
    capacity = number
  })
  default = {
    name     = "Basic"
    tier     = "Basic"
    capacity = 5
  }
}

variable "sql_admin_username" {
  description = "Administrator username for SQL Server"
  type        = string
  default     = "sqladmin"
  sensitive   = true
}

variable "sql_admin_password" {
  description = "Administrator password for SQL Server (use Key Vault or environment variable)"
  type        = string
  sensitive   = true
}

variable "enable_monitoring" {
  description = "Enable Application Insights and Log Analytics"
  type        = bool
  default     = true
}

variable "enable_key_vault" {
  description = "Enable Azure Key Vault for secrets management"
  type        = bool
  default     = true
}

variable "enable_deployment_slots" {
  description = "Enable deployment slots for blue-green deployments"
  type        = bool
  default     = true
}

variable "deployment_slot_name" {
  description = "Name of the deployment slot"
  type        = string
  default     = "staging"
}

variable "allowed_ip_addresses" {
  description = "List of IP addresses allowed to access SQL Server"
  type        = list(string)
  default     = []
}

variable "enable_private_endpoint" {
  description = "Enable private endpoints for SQL Database and Key Vault"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}

variable "backup_retention_days" {
  description = "Number of days to retain App Service backups"
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 30
    error_message = "Backup retention must be between 1 and 30 days."
  }
}

variable "cost_center" {
  description = "Cost center for resource tagging and billing"
  type        = string
  default     = "Engineering"
}

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "enable_auto_scaling" {
  description = "Enable auto-scaling for App Service Plan"
  type        = bool
  default     = false
}

variable "min_instances" {
  description = "Minimum number of instances for auto-scaling"
  type        = number
  default     = 1

  validation {
    condition     = var.min_instances >= 1 && var.min_instances <= 10
    error_message = "Minimum instances must be between 1 and 10."
  }
}

variable "max_instances" {
  description = "Maximum number of instances for auto-scaling"
  type        = number
  default     = 3

  validation {
    condition     = var.max_instances >= 1 && var.max_instances <= 30
    error_message = "Maximum instances must be between 1 and 30."
  }
}

variable "enable_sql_threat_detection" {
  description = "Enable Advanced Threat Protection for SQL Database"
  type        = bool
  default     = false
}

variable "enable_app_service_logs" {
  description = "Enable detailed logging for App Service"
  type        = bool
  default     = true
}
variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
