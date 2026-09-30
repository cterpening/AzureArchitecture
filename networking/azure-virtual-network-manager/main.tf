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

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "this" {
  name     = "rg-vnetmgr-${var.environment}"
  location = var.location
  tags     = local.tags
}

variable "location" {
  type    = string
  default = "eastus2"
}
variable "environment" {
  type    = string
  default = "prod"
}
variable "owner" {
  type    = string
  default = "network-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-NET-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "vnetmgr"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_network_manager" "this" {
  name                = "vnm-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location

  scope {
    subscription_ids = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  }

  scope_accesses = ["Connectivity", "SecurityAdmin"]
  description    = "Virtual Network Manager for ${var.environment}"

  tags = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "network_manager_id" {
  value = azurerm_network_manager.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-virtual-network-manager"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-virtual-network-manager"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-virtual-network-manager"
  target_resource_id         = azurerm_network_manager.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

