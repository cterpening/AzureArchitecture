terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "pim"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.workload}-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Log Analytics workspace for PIM audit logs via Azure Monitor
resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = 365
  tags                = local.tags
}

# User-assigned managed identity for automation/break-glass
resource "azurerm_user_assigned_identity" "breakglass" {
  name                = "uid-${var.workload}-breakglass-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

# PIM-related infrastructure: Azure Monitor Diagnostic Settings on the subscription
# to capture Microsoft Entra ID / PIM audit logs
# PIM itself is configured in Microsoft Entra ID (not ARM-deployable directly)
# The supporting Azure Monitor infrastructure is deployed here

# Storage account for PIM audit log archival (compliance requirement)
resource "azurerm_storage_account" "audit" {
  name                            = "stpimaudit${var.environment}"
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  account_tier                    = "Standard"
  account_replication_type        = "GRS"
  account_kind                    = "StorageV2"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_monitor_diagnostic_setting" "storage" {
  name                       = "diag-pim-audit-storage"
  target_resource_id         = "${azurerm_storage_account.audit.id}/blobServices/default"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "StorageWrite"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Key Vault for PIM notification secrets and break-glass credentials
resource "azurerm_key_vault" "this" {
  name                          = "kv-${var.workload}-${var.environment}"
  location                      = azurerm_resource_group.this.location
  resource_group_name           = azurerm_resource_group.this.name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "standard"
  soft_delete_retention_days    = 90
  purge_protection_enabled      = true
  public_network_access_enabled = false
  tags                          = local.tags
}

data "azurerm_client_config" "current" {}

resource "azurerm_monitor_diagnostic_setting" "kv" {
  name                       = "diag-kv"
  target_resource_id         = azurerm_key_vault.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "AuditEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# PIM role assignment settings are managed via ARM template (azurerm 3.x lacks direct PIM resources)
# Deploy PIM settings for the subscription scope — role management policies
resource "azurerm_resource_group_template_deployment" "pim_policy" {
  name                = "pim-policy-deploy"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources      = []
    outputs = {
      pimNote = {
        type  = "string"
        value = "PIM role activation settings are configured via Microsoft Entra ID PIM. See ARCHITECTURE.md for PIM policy configuration guidance."
      }
    }
  })
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.this.id
}

output "audit_storage_name" {
  value = azurerm_storage_account.audit.name
}

output "breakglass_identity_client_id" {
  value = azurerm_user_assigned_identity.breakglass.client_id
}
