variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
}

variable "resource_prefix" {
  description = "Prefix for all resource names"
  type        = string
  default     = "basicweb"
}

variable "resource_group_name" {
  description = "Name of the resource group (will be created if it doesn't exist)"
  type        = string
  default     = null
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
    Workload           = "BasicWebApp"
    ManagedBy          = "Terraform"
    Owner              = "Platform-Team"
    CostCenter         = "Engineering"
    DataClassification = "Internal"
  }
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30
}

variable "sql_admin_username" {
  description = "SQL Server administrator username"
  type        = string
  default     = "sqladmin"
}

variable "sql_aad_admin_login" {
  description = "Azure AD admin login name for SQL Server"
  type        = string
}

variable "sql_aad_admin_object_id" {
  description = "Azure AD admin object ID for SQL Server"
  type        = string
}

variable "database_name" {
  description = "Name of the SQL database"
  type        = string
  default     = "AppDatabase"
}

variable "database_max_size_gb" {
  description = "Maximum size of the database in GB"
  type        = number
  default     = 2
}

variable "database_sku" {
  description = "SKU for the SQL database (e.g., Basic, S0, S1, P1)"
  type        = string
  default     = "S0"
}

variable "database_zone_redundant" {
  description = "Enable zone redundancy for the database"
  type        = bool
  default     = false
}

variable "app_service_sku" {
  description = "SKU for the App Service Plan (e.g., B1, S1, P1v2)"
  type        = string
  default     = "B1"
}

variable "app_service_always_on" {
  description = "Enable Always On for App Service"
  type        = bool
  default     = false
}

variable "dotnet_version" {
  description = ".NET version for the App Service"
  type        = string
  default     = "10.0"
}

variable "environment" {
  description = "Environment name (Development, Staging, Production)"
  type        = string
  default     = "Development"
}

variable "health_check_path" {
  description = "Health check endpoint path"
  type        = string
  default     = "/health"
}

variable "enable_staging_slot" {
  description = "Enable staging deployment slot"
  type        = bool
  default     = false
}
variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "production_sql_secret_uri" {
  description = "Optional HTTPS URI of the application's SQL connection secret for production. Use a versionless Key Vault secret URI for rotation."
  type        = string
  default     = null

  validation {
    condition     = var.production_sql_secret_uri == null || can(regex("^https://[A-Za-z0-9.-]+/secrets/[A-Za-z0-9-]+$", var.production_sql_secret_uri))
    error_message = "Supply a versionless Key Vault secret URI, such as https://app-vault.vault.azure.net/secrets/app-sql."
  }
}

variable "staging_sql_secret_uri" {
  description = "Optional HTTPS URI of the application's SQL connection secret for staging. Use a versionless Key Vault secret URI for rotation."
  type        = string
  default     = null

  validation {
    condition     = var.staging_sql_secret_uri == null || can(regex("^https://[A-Za-z0-9.-]+/secrets/[A-Za-z0-9-]+$", var.staging_sql_secret_uri))
    error_message = "Supply a versionless Key Vault secret URI, such as https://app-vault.vault.azure.net/secrets/app-sql."
  }
}
