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
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}

data "azurerm_client_config" "current" {}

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
    DataClassification = "Internal"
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
# Key Vault (App Config references KV for secrets)
# ---------------------------------------------------------------------------

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "standard"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

# Deployer gets Key Vault Administrator to seed example secret
resource "azurerm_role_assignment" "deployer_kv_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Example secret stored in Key Vault and referenced from App Config
resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = "placeholder-rotate-me"
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.deployer_kv_admin]
}

# ---------------------------------------------------------------------------
# User-assigned identity for App Configuration → Key Vault references
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "appconfig" {
  name                = "id-${var.project_name}-appconfig-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_role_assignment" "appconfig_kv_reader" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.appconfig.principal_id
}

# ---------------------------------------------------------------------------
# App Configuration Store (Standard — required for geo-replication + RBAC)
# ---------------------------------------------------------------------------

resource "azurerm_app_configuration" "main" {
  name                       = "appcs-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  sku                        = var.sku
  local_auth_enabled         = false
  public_network_access      = "Enabled"
  purge_protection_enabled   = var.sku == "standard" ? true : false
  soft_delete_retention_days = var.sku == "standard" ? 7 : null
  tags                       = local.common_tags

  identity {
    type = "UserAssigned"
    identity_ids = [
      azurerm_user_assigned_identity.appconfig.id
    ]
  }
}

# RBAC — deployer gets App Configuration Data Owner to seed values
resource "azurerm_role_assignment" "deployer_appconfig_owner" {
  scope                = azurerm_app_configuration.main.id
  role_definition_name = "App Configuration Data Owner"
  principal_id         = data.azurerm_client_config.current.object_id
}

# ---------------------------------------------------------------------------
# Seed key-values and feature flags
# ---------------------------------------------------------------------------

resource "azurerm_app_configuration_key" "api_base_url" {
  configuration_store_id = azurerm_app_configuration.main.id
  key                    = "api:baseUrl"
  label                  = var.environment
  value                  = "https://api.${var.project_name}.example.com"
  content_type           = "text/plain"

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

resource "azurerm_app_configuration_key" "max_retry_count" {
  configuration_store_id = azurerm_app_configuration.main.id
  key                    = "api:maxRetryCount"
  label                  = var.environment
  value                  = "3"
  content_type           = "application/json"

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

# Key Vault reference — App Config resolves this from Key Vault at runtime
resource "azurerm_app_configuration_key" "db_password_ref" {
  configuration_store_id = azurerm_app_configuration.main.id
  key                    = "db:password"
  label                  = var.environment
  type                   = "vault"
  vault_key_reference    = azurerm_key_vault_secret.db_password.versionless_id
  content_type           = "application/vnd.microsoft.appconfig.keyvaultref+json;charset=utf-8"

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

# Feature flag — beta UI
resource "azurerm_app_configuration_feature" "beta_ui" {
  configuration_store_id = azurerm_app_configuration.main.id
  description            = "Enables the redesigned beta UI experience"
  name                   = "BetaUI"
  label                  = var.environment
  enabled                = false

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

# Feature flag — dark mode
resource "azurerm_app_configuration_feature" "dark_mode" {
  configuration_store_id = azurerm_app_configuration.main.id
  description            = "Enables dark mode theme for all users"
  name                   = "DarkMode"
  label                  = var.environment
  enabled                = true

  depends_on = [azurerm_role_assignment.deployer_appconfig_owner]
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "appconfig_diag" {
  name                       = "diag-appcs-${local.resource_suffix}"
  target_resource_id         = azurerm_app_configuration.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "Audit"
  }

  enabled_log {
    category = "HttpRequest"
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

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "sku" {
  description = "App Configuration SKU: free or standard. Standard required for geo-replication and purge protection."
  type        = string
  default     = "standard"
  validation {
    condition     = contains(["free", "standard"], var.sku)
    error_message = "Must be free or standard."
  }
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

output "app_configuration_id" {
  value = azurerm_app_configuration.main.id
}

output "app_configuration_endpoint" {
  value = azurerm_app_configuration.main.endpoint
}

output "user_assigned_identity_id" {
  value = azurerm_user_assigned_identity.appconfig.id
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
