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
  default = "app-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-APP-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "spring-apps"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-spring-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_spring_cloud_service" "this" {
  name                = "spring-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku_name            = "B0"
  tags                = local.tags
}

resource "azurerm_spring_cloud_app" "this" {
  name                = "app-main"
  resource_group_name = azurerm_resource_group.this.name
  service_name        = azurerm_spring_cloud_service.this.name

  identity {
    type = "SystemAssigned"
  }
}

output "spring_service_id" {
  value = azurerm_spring_cloud_service.this.id
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-spring-apps"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-spring-apps"
  target_resource_id         = azurerm_spring_cloud_service.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

