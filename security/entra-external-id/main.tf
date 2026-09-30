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
  default = "global"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "entra-b2c"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

variable "data_classification" {
  type    = string
  default = "Confidential"
}

variable "b2c_display_name" {
  type    = string
  default = "MyB2CTenant"
}

variable "b2c_domain" {
  type    = string
  default = "myb2ctenant.onmicrosoft.com"
}

variable "b2c_country_code" {
  type    = string
  default = "US"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.workload}-${var.environment}"
  location = "eastus"
  tags     = local.tags
}

resource "azurerm_aadb2c_directory" "this" {
  country_code            = var.b2c_country_code
  data_residency_location = "United States"
  display_name            = var.b2c_display_name
  domain_name             = var.b2c_domain
  resource_group_name     = azurerm_resource_group.this.name
  sku_name                = "PremiumP1"
  tags                    = local.tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-entra-external-id"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-entra-external-id"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-entra-external-id"
  target_resource_id         = azurerm_aadb2c_directory.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

