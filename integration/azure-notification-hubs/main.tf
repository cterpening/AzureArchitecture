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
  default = "CC-INT-003"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "notification-hubs"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-notif-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_notification_hub_namespace" "this" {
  name                = "nhns-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  namespace_type      = "NotificationHub"
  sku_name            = "Free"
  tags                = local.tags
}

resource "azurerm_notification_hub" "this" {
  name                = "nh-${var.environment}"
  namespace_name      = azurerm_notification_hub_namespace.this.name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

output "notification_hub_id" {
  value = azurerm_notification_hub.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-notification-hubs"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-notification-hubs"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-notification-hubs"
  target_resource_id         = azurerm_notification_hub.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

