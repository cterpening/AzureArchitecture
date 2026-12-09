variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "East US"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "api-gateway"
}

variable "app_gateway_sku_name" {
  description = "SKU name for Application Gateway (must be WAF_v2)"
  type        = string
  default     = "WAF_v2"
  validation {
    condition     = var.app_gateway_sku_name == "WAF_v2"
    error_message = "Only WAF_v2 SKU is supported for this implementation."
  }
}

variable "app_gateway_sku_tier" {
  description = "SKU tier for Application Gateway (must be WAF_v2)"
  type        = string
  default     = "WAF_v2"
}

variable "app_gateway_capacity" {
  description = "Number of instances for Application Gateway"
  type        = number
  default     = 2
  validation {
    condition     = var.app_gateway_capacity >= 1 && var.app_gateway_capacity <= 32
    error_message = "Capacity must be between 1 and 32."
  }
}

variable "apim_sku_name" {
  description = "SKU for API Management (Developer, Standard, Premium)"
  type        = string
  default     = "Developer"
  validation {
    condition     = contains(["Developer", "Standard", "Premium"], var.apim_sku_name)
    error_message = "APIM SKU must be Developer, Standard, or Premium."
  }
}

variable "apim_publisher_name" {
  description = "Name of the API Management publisher"
  type        = string
  default     = "API Publisher"
}

variable "apim_publisher_email" {
  description = "Email of the API Management publisher"
  type        = string
  default     = "admin@contoso.com"
}

variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "app_gateway_subnet_cidr" {
  description = "CIDR block for Application Gateway subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "apim_subnet_cidr" {
  description = "CIDR block for API Management subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "backend_subnet_cidr" {
  description = "CIDR block for backend services subnet"
  type        = string
  default     = "10.0.3.0/24"
}

variable "waf_mode" {
  description = "Web Application Firewall mode (Detection or Prevention)"
  type        = string
  default     = "Prevention"
  validation {
    condition     = contains(["Detection", "Prevention"], var.waf_mode)
    error_message = "WAF mode must be Detection or Prevention."
  }
}

variable "enable_https_only" {
  description = "Enable HTTPS only for Application Gateway"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log retention in days for Log Analytics"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}

variable "tags" {
  description = "Additional tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
