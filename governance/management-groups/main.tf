terraform {
  required_version = ">= 1.3.0"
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

# Subscription data source for tenant-scoped identity + monitoring resources
data "azurerm_subscription" "current" {}

# Resource group for monitoring infrastructure (management-groups pattern is tenant-scoped)
resource "azurerm_resource_group" "monitoring" {
  name     = "rg-mgmt-groups-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-mgmt-groups"
  resource_group_name = azurerm_resource_group.monitoring.name
  location            = azurerm_resource_group.monitoring.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-mgmt-groups-${var.environment}"
  resource_group_name = azurerm_resource_group.monitoring.name
  location            = azurerm_resource_group.monitoring.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-mgmt-groups"
  target_resource_id         = azurerm_resource_group.monitoring.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }
}
