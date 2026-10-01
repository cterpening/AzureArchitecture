variable "project_name" {
  description = "Project name used in resource naming (lowercase alphanumeric and hyphens, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric with hyphens, max 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure region for management-plane resources"
  type        = string
  default     = "eastus2"
}

variable "tags" {
  description = "Additional tags to merge onto all resources"
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------
# Arc-enabled servers
# ---------------------------------------------------------------------------

variable "arc_servers" {
  description = "On-premises servers to onboard to Azure Arc. Each entry must already have the Connected Machine agent installed; Terraform imports the resulting resource."
  type = list(object({
    name     = string
    os_type  = string           # "windows" or "linux"
    location = optional(string) # defaults to var.location
  }))
  default = []
  validation {
    condition     = alltrue([for s in var.arc_servers : contains(["windows", "linux"], s.os_type)])
    error_message = "os_type must be 'windows' or 'linux'."
  }
}

# ---------------------------------------------------------------------------
# Arc-enabled Kubernetes
# ---------------------------------------------------------------------------

variable "arc_kubernetes_clusters" {
  description = "On-premises Kubernetes clusters to register with Azure Arc. Each cluster must be connected before the Terraform resource is imported."
  type = list(object({
    name     = string
    location = optional(string)
  }))
  default = []
}

variable "enable_gitops" {
  description = "Enable GitOps (Flux v2) on Arc-enabled Kubernetes clusters"
  type        = bool
  default     = true
}

variable "gitops_repo_url" {
  description = "HTTPS URL of the GitOps repository (required when enable_gitops = true)"
  type        = string
  default     = ""
}

variable "gitops_repo_branch" {
  description = "Git branch to sync from the GitOps repository"
  type        = string
  default     = "main"
}

variable "gitops_repo_path" {
  description = "Path within the GitOps repository that contains cluster manifests"
  type        = string
  default     = "./clusters"
}

variable "enable_container_insights" {
  description = "Deploy the Azure Monitor Container Insights extension on Arc-enabled Kubernetes clusters"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# Governance and compliance
# ---------------------------------------------------------------------------

variable "enable_policy_initiative" {
  description = "Assign the built-in Azure Arc governance policy initiative to the resource group"
  type        = bool
  default     = true
}

variable "enable_defender" {
  description = "Enable Microsoft Defender for Servers (Plan 2) on Arc-enabled servers"
  type        = bool
  default     = false
}

variable "enable_update_management" {
  description = "Deploy the Updates Log Analytics solution for Azure Automation Update Management"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# Supporting services
# ---------------------------------------------------------------------------

variable "log_retention_days" {
  description = "Log Analytics workspace data retention in days"
  type        = number
  default     = 90
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "key_vault_sku" {
  description = "Key Vault SKU tier"
  type        = string
  default     = "standard"
  validation {
    condition     = contains(["standard", "premium"], var.key_vault_sku)
    error_message = "key_vault_sku must be 'standard' or 'premium'."
  }
}

variable "owner" {
  description = "Team or individual responsible for this deployment (used in tags)"
  type        = string
  default     = "platform-team"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (used in tags)"
  type        = string
  default     = "shared"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
