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
  default = "integration-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-INT-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "logic-apps-consumption"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-la-consumption-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_logic_app_workflow" "this" {
  name                = "la-consumption-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-la-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

output "logic_app_id" {
  value = azurerm_logic_app_workflow.this.id
}

output "logic_app_access_endpoint" {
  value = azurerm_logic_app_workflow.this.access_endpoint
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-logic-apps-consumption"
  target_resource_id         = azurerm_logic_app_workflow.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

