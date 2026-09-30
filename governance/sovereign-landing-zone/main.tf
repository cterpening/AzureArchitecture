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
  default = "usgovvirginia"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "workload" {
  type    = string
  default = "sovereign-lz"
}

variable "owner" {
  type    = string
  default = "cloud-governance"
}

variable "cost_center" {
  type    = string
  default = "CC-GOV-001"
}

variable "data_classification" {
  type    = string
  default = "Confidential"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.workload}-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Log Analytics for sovereign audit trail
resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 365
  tags                = local.tags
}

# Azure Key Vault with customer-managed key (CMK) requirement
resource "azurerm_key_vault" "this" {
  name                        = "kv-${var.workload}-${var.environment}"
  resource_group_name         = azurerm_resource_group.this.name
  location                    = azurerm_resource_group.this.location
  sku_name                    = "premium"
  tenant_id                   = "00000000-0000-0000-0000-000000000000"
  enabled_for_disk_encryption = true
  purge_protection_enabled    = true
  soft_delete_retention_days  = 90
  tags                        = local.tags
}

# Policy assignment — Sovereign guardrails (e.g., allowed regions)
# Policy: Allowed locations (built-in)
resource "azurerm_subscription_policy_assignment" "allowed_locations" {
  name                 = "sovereign-allowed-locations"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c"
  subscription_id      = "/subscriptions/00000000-0000-0000-0000-000000000000"
  display_name         = "Sovereign — Allowed locations"
  location             = var.location

  identity {
    type = "SystemAssigned"
  }

  parameters = jsonencode({
    listOfAllowedLocations = {
      value = ["usgovvirginia", "usgovtexas", "usgovarizona"]
    }
  })
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-sovereign-landing-zone"
  target_resource_id         = azurerm_management_group.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

