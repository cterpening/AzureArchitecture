variable "resource_prefix" {
  description = "Prefix for all resource names"
  type        = string
  default     = "multiregionweb"
}

variable "primary_location" {
  description = "Primary Azure region"
  type        = string
  default     = "eastus"
}

variable "secondary_location" {
  description = "Secondary Azure region"
  type        = string
  default     = "westus2"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Environment        = "Production"
    Workload           = "MultiRegionWebApp"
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

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "traffic_manager_profile_name" {
  description = "Name of the Traffic Manager profile"
  type        = string
  default     = "tm-multiregionweb-prod"
}

variable "traffic_manager_dns_name" {
  description = "Relative DNS name for Traffic Manager"
  type        = string
  default     = "tm-multiregionweb-prod"
}

variable "traffic_manager_ttl" {
  description = "DNS TTL for Traffic Manager profile"
  type        = number
  default     = 30
}

variable "sql_admin_username" {
  description = "SQL Server administrator username"
  type        = string
  default     = "sqladmin"
}

variable "sql_aad_admin_login" {
  description = "Azure AD administrator login for SQL Server"
  type        = string
}

variable "sql_aad_admin_object_id" {
  description = "Azure AD administrator object ID for SQL Server"
  type        = string
}

variable "database_name" {
  description = "Name of the SQL database in each region"
  type        = string
  default     = "AppDatabase"
}

variable "database_max_size_gb" {
  description = "Maximum size of the database in GB"
  type        = number
  default     = 2
}

variable "database_sku" {
  description = "SKU for the SQL database"
  type        = string
  default     = "S0"
}

variable "database_zone_redundant" {
  description = "Enable zone redundancy for SQL databases"
  type        = bool
  default     = false
}

variable "app_service_sku" {
  description = "SKU for the App Service plans"
  type        = string
  default     = "S1"
}

variable "app_service_always_on" {
  description = "Enable Always On for regional web apps"
  type        = bool
  default     = true
}

variable "dotnet_version" {
  description = ".NET version for regional web apps and staging slots"
  type        = string
  default     = "10.0"
}

variable "environment" {
  description = "Application environment name"
  type        = string
  default     = "Production"
}

variable "health_check_path" {
  description = "Health check path used by App Service and Traffic Manager"
  type        = string
  default     = "/health"
}

variable "enable_staging_slot" {
  description = "Enable staging slots for both regional web apps"
  type        = bool
  default     = true
}
variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
