variable "resource_prefix" {
  description = "Prefix for all resource names"
  type        = string
  default     = "staticweb"
}

variable "location" {
  description = "Azure region for resource group"
  type        = string
  default     = "eastus"
}

variable "swa_location" {
  description = "Azure region for Static Web App (limited regions available)"
  type        = string
  default     = "eastus2"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Environment        = "Development"
    Workload           = "StaticWebsite"
    ManagedBy          = "Terraform"
    Owner              = "Platform-Team"
    CostCenter         = "Engineering"
    DataClassification = "Public"
  }
}

variable "sku_tier" {
  description = "SKU tier for Static Web App"
  type        = string
  default     = "Free"
  validation {
    condition     = contains(["Free", "Standard"], var.sku_tier)
    error_message = "SKU tier must be either Free or Standard."
  }
}

variable "sku_size" {
  description = "SKU size for Static Web App"
  type        = string
  default     = "Free"
  validation {
    condition     = contains(["Free", "Standard"], var.sku_size)
    error_message = "SKU size must be either Free or Standard."
  }
}

variable "custom_domain" {
  description = "Custom domain name for the static web app (leave empty to skip)"
  type        = string
  default     = ""
}

variable "enable_application_insights" {
  description = "Enable Application Insights for monitoring"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30
}
variable "enable_monitoring" {
  description = "Enable monitoring resources (Log Analytics, UAMI, diagnostic settings)"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30
}
