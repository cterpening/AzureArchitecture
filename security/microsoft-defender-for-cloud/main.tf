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
  default = "security-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-SEC-002"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "defender-for-cloud"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-defender-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-defender-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

resource "azurerm_security_center_workspace" "this" {
  scope        = "/subscriptions/00000000-0000-0000-0000-000000000000"
  workspace_id = azurerm_log_analytics_workspace.this.id
}

resource "azurerm_security_center_contact" "this" {
  email               = var.owner
  phone               = "+1-555-000-0001"
  alert_notifications = true
  alerts_to_admins    = true
}

output "log_workspace_id" {
  value = azurerm_log_analytics_workspace.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-microsoft-defender-for-cloud"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-microsoft-defender-for-cloud"
  target_resource_id         = azurerm_security_center_subscription_pricing.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

