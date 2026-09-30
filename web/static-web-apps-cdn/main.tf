terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Public"
  }, var.tags)
}

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

# ---------------------------------------------------------------------------
# Log Analytics
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Storage Account — static content + media assets (Blob CDN origin)
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "assets" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "GRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags

  blob_properties {
    cors_rule {
      allowed_headers    = ["*"]
      allowed_methods    = ["GET", "HEAD", "OPTIONS"]
      allowed_origins    = ["*"]
      exposed_headers    = ["ETag"]
      max_age_in_seconds = 3600
    }

    delete_retention_policy {
      days = 7
    }
  }

  static_website {
    index_document     = "index.html"
    error_404_document = "404.html"
  }
}

resource "azurerm_storage_container" "media" {
  name                  = "media"
  storage_account_name  = azurerm_storage_account.assets.name
  container_access_type = "blob"
}

# ---------------------------------------------------------------------------
# Azure Static Web App (managed hosting for SPA / SSG / SSR)
# ---------------------------------------------------------------------------

resource "azurerm_static_web_app" "main" {
  name                = "swa-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.static_web_app_location
  sku_tier            = var.swa_sku_tier
  sku_size            = var.swa_sku_size
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# CDN Profile + endpoint (Azure CDN — serves both SWA custom domain and Blob assets)
# ---------------------------------------------------------------------------

resource "azurerm_cdn_profile" "main" {
  name                = "cdn-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = "global"
  sku                 = var.cdn_sku
  tags                = local.common_tags
}

# CDN endpoint for Blob storage (media assets)
resource "azurerm_cdn_endpoint" "assets" {
  name                = "cdn-assets-${var.project_name}-${local.resource_suffix}"
  profile_name        = azurerm_cdn_profile.main.name
  resource_group_name = azurerm_resource_group.main.name
  location            = "global"
  tags                = local.common_tags

  origin {
    name      = "blob-origin"
    host_name = azurerm_storage_account.assets.primary_blob_host
  }

  origin_host_header = azurerm_storage_account.assets.primary_blob_host

  is_http_allowed  = false
  is_https_allowed = true

  querystring_caching_behaviour = "IgnoreQueryString"

  delivery_rule {
    name  = "EnforceHTTPS"
    order = 1

    request_scheme_condition {
      operator     = "Equal"
      match_values = ["HTTP"]
    }

    url_redirect_action {
      redirect_type = "PermanentRedirect"
      protocol      = "Https"
    }
  }
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "cdn_diag" {
  name                       = "diag-cdn-${local.resource_suffix}"
  target_resource_id         = azurerm_cdn_endpoint.assets.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AzureCdnAccessLog"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_diagnostic_setting" "storage_diag" {
  name                       = "diag-st-${local.resource_suffix}"
  target_resource_id         = "${azurerm_storage_account.assets.id}/blobServices/default"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "StorageRead"
  }

  enabled_log {
    category = "StorageWrite"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "static_web_app_location" {
  description = "SWA is a global resource; valid locations: centralus, eastus2, eastasia, westeurope, westus2"
  type        = string
  default     = "eastus2"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "swa_sku_tier" {
  description = "Free or Standard"
  type        = string
  default     = "Standard"
}

variable "swa_sku_size" {
  description = "Free or Standard"
  type        = string
  default     = "Standard"
}

variable "cdn_sku" {
  description = "Standard_Microsoft | Standard_Akamai | Standard_Verizon | Premium_Verizon"
  type        = string
  default     = "Standard_Microsoft"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "static_web_app_name" {
  value = azurerm_static_web_app.main.name
}

output "static_web_app_default_host_name" {
  value = azurerm_static_web_app.main.default_host_name
}

output "static_web_app_api_key" {
  value     = azurerm_static_web_app.main.api_key
  sensitive = true
}

output "storage_account_name" {
  value = azurerm_storage_account.assets.name
}

output "storage_static_website_url" {
  value = azurerm_storage_account.assets.primary_web_endpoint
}

output "cdn_endpoint_hostname" {
  value = azurerm_cdn_endpoint.assets.fqdn
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-static-cdn"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}
