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
  default     = "Data-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Analytics"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
}

variable "synapse_admin_login" {
  description = "Synapse SQL admin login"
  type        = string
  default     = "sqladmin"
}

variable "synapse_admin_password" {
  description = "Synapse SQL admin password"
  type        = string
  sensitive   = true
  nullable    = false
}

variable "storage_replication" {
  description = "ADLS Gen2 replication type"
  type        = string
  default     = "LRS"
  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "GZRS"], var.storage_replication)
    error_message = "Must be LRS, ZRS, GRS, or GZRS."
  }
}

variable "enable_private_endpoints" {
  description = <<-EOT
    Disable public network access and use managed private endpoints for Synapse.
    Why: Synapse workspaces process sensitive data; managed VNet + private endpoints
    prevents data exfiltration and satisfies compliance requirements.
    Trade-off: requires managed_virtual_network_enabled (already on); Synapse
    managed private endpoints require approval workflow.
  EOT
  type        = bool
  default     = false
}

variable "enable_budget_alert" {
  description = <<-EOT
    Create an Azure Monitor budget alert for this resource group.
    Why: Synapse dedicated SQL pools (~$1.20/DWU/hour) and Spark pools can
    generate significant costs; early warning prevents bill shock.
    Trade-off: requires budget_contact_email to be set.
  EOT
  type        = bool
  default     = false
}

variable "budget_amount" {
  description = "Monthly budget in USD (used when enable_budget_alert = true)"
  type        = number
  default     = 1000
}

variable "budget_contact_email" {
  description = "Email address for budget alert notifications"
  type        = string
  default     = ""
}

variable "enable_data_exfiltration_protection" {
  description = <<-EOT
    Enable Synapse data exfiltration protection.
    Why: prevents data from being sent to unauthorized external storage accounts
    or services — required for regulated data workloads.
    Trade-off: once enabled, cannot be disabled; restricts outbound connectivity
    to approved endpoints only.
  EOT
  type        = bool
  default     = false
}

variable "enable_dedicated_sql_pool" {
  description = "Deploy a dedicated SQL pool (significant cost)"
  type        = bool
  default     = false
}

variable "dedicated_sql_pool_sku" {
  description = "Dedicated SQL pool DWU (e.g., DW100c)"
  type        = string
  default     = "DW100c"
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
