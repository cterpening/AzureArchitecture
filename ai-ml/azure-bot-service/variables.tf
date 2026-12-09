variable "location" {
  type    = string
  default = "eastus2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "bot"
}

variable "owner" {
  type    = string
  default = "ai-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "microsoft_app_id" {
  description = "Microsoft App (client) ID for the bot registration. Must be pre-created in Azure AD."
  type        = string
  default     = "00000000-0000-0000-0000-000000000000"
}

variable "sku" {
  description = "Bot Service SKU (F0 = free, S1 = standard)."
  type        = string
  default     = "F0"
}

variable "endpoint" {
  description = "Bot messaging endpoint URL."
  type        = string
  default     = "https://placeholder.azurewebsites.net/api/messages"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}

variable "microsoft_app_tenant_id" {
  description = "Home tenant ID of a single-tenant bot app registration. Omit for an existing multi-tenant bot."
  type        = string
  default     = null
}
