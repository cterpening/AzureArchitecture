variable "resource_prefix" {
  description = "Prefix for all resource names"
  type        = string
  default     = "svrlessapi"
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "eastus"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Environment        = "Development"
    Workload           = "ServerlessAPI"
    ManagedBy          = "Terraform"
    Owner              = "Platform-Team"
    CostCenter         = "Engineering"
    DataClassification = "Confidential"
  }
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30
}

variable "function_app_plan_sku" {
  description = "Flex Consumption plan SKU. Existing Y1 or Premium deployments require a separate Flex app."
  type        = string
  default     = "FC1"

  validation {
    condition     = var.function_app_plan_sku == "FC1"
    error_message = "The Flex Consumption starter requires FC1. Migrate classic Consumption or Premium apps to a separate Flex app before switching traffic."
  }
}

variable "function_app_always_on" {
  description = "Keep one HTTP instance always ready on Flex Consumption. This incurs baseline charges."
  type        = bool
  default     = false
}

variable "dotnet_version" {
  description = ".NET version for the Function App"
  type        = string
  default     = "11.0"
}

variable "environment" {
  description = "Environment name (Development, Staging, Production)"
  type        = string
  default     = "Development"
}

variable "cors_allowed_origins" {
  description = "List of allowed CORS origins"
  type        = list(string)
  default     = ["*"]
}

variable "apim_publisher_name" {
  description = "API Management publisher name"
  type        = string
}

variable "apim_publisher_email" {
  description = "API Management publisher email"
  type        = string
}

variable "apim_sku" {
  description = "API Management SKU (Developer_1, Basic_1, Standard_1, Premium_1)"
  type        = string
  default     = "Developer_1"
}

variable "apim_subscription_required" {
  description = "Require subscription key for API access"
  type        = bool
  default     = true
}

variable "configure_api_backend" {
  description = "Create the API, operations, credential and backend policy. Set false in a new environment to publish and verify the Flex app before configuring the gateway."
  type        = bool
  default     = true
}

variable "function_key_revision" {
  description = "Change this nonsecret label after rotating the default Functions host key to refresh the gateway named value."
  type        = string
  default     = "1"
}

variable "apim_rate_limit_calls" {
  description = "Number of calls allowed per rate limit period"
  type        = number
  default     = 100
}

variable "apim_rate_limit_period" {
  description = "Rate limit period in seconds"
  type        = number
  default     = 60
}

variable "enable_cosmos_db" {
  description = "Enable Cosmos DB deployment"
  type        = bool
  default     = false
}

variable "cosmos_database_name" {
  description = "Name of the Cosmos DB database"
  type        = string
  default     = "ApiDatabase"
}

variable "cosmos_container_name" {
  description = "Name of the Cosmos DB container"
  type        = string
  default     = "Items"
}

variable "cosmos_throughput" {
  description = "Cosmos DB throughput (RU/s)"
  type        = number
  default     = 400
}

variable "monthly_budget_amount" {
  description = "Monthly budget cap in USD for the resource group."
  type        = number
  default     = 200
}

variable "budget_alert_email" {
  description = "Email address to receive budget alert notifications."
  type        = string
  default     = "platform-team@example.com"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
