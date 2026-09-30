# Hub-Spoke Network Topology
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and computed variables
# - resource-group.tf: Resource group definition
# - hub-vnet.tf: Hub virtual network and subnets
# - firewall.tf: Azure Firewall resources
# - spokes.tf: Spoke virtual networks and associated resources
# - peering.tf: VNet peering between hub and spokes
# - management-lock.tf: Resource locks
# - variables.tf: Input variables
# - outputs.tf: Output values

terraform {
  required_version = ">= 1.5.0"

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
resource "azurerm_user_assigned_identity" "main" {
  name                = "id-hub-spoke-topology"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-hub-spoke-topology"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-hub-spoke-topology"
  target_resource_id         = azurerm_virtual_network.hub.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

