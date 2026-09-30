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
  default = "eastus2"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "owner" {
  type    = string
  default = "platform-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-PLT-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "aks-fleet"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-aks-fleet-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_kubernetes_fleet_manager" "this" {
  name                = "fleet-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-fleet-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

output "fleet_id" {
  value = azurerm_kubernetes_fleet_manager.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-kubernetes-fleet"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-kubernetes-fleet"
  target_resource_id         = azurerm_kubernetes_fleet_manager.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

