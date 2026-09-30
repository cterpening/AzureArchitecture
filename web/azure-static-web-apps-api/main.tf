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
  default = "web-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-WEB-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "static-web-api"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "public"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-swa-api-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_static_web_app" "this" {
  name                = "swa-api-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = "eastus2"
  sku_tier            = "Standard"
  sku_size            = "Standard"
  tags                = local.tags
}

resource "azurerm_application_insights" "this" {
  name                = "appi-swa-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  application_type    = "web"
  tags                = local.tags
}

output "swa_default_hostname" {
  value = azurerm_static_web_app.this.default_host_name
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-static-web-apps-api"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-static-web-apps-api"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-static-web-apps-api"
  target_resource_id         = azurerm_static_site.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

