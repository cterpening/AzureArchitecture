terraform {
  required_version = ">= 1.13.5, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 3.117.1"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-grafana-prometheus"
  target_resource_id         = (var.grafana_sku == "Standard" ? module.grafana[0].resource_id : azurerm_dashboard_grafana.legacy[0].id)
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }
}
