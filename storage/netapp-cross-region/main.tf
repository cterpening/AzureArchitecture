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
  default = "eastus"
}

variable "secondary_location" {
  type    = string
  default = "westus2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "netapp-crr"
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
  default = "Internal"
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

resource "azurerm_resource_group" "primary" {
  name     = "rg-${var.workload}-primary-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = "rg-${var.workload}-secondary-${var.environment}"
  location = var.secondary_location
  tags     = local.tags
}

resource "azurerm_netapp_account" "primary" {
  name                = "anf-primary-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  tags                = local.tags
}

resource "azurerm_netapp_pool" "primary" {
  name                = "pool-primary-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  account_name        = azurerm_netapp_account.primary.name
  service_level       = "Premium"
  size_in_tb          = 4
  tags                = local.tags
}

resource "azurerm_netapp_account" "secondary" {
  name                = "anf-secondary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  tags                = local.tags
}

resource "azurerm_netapp_pool" "secondary" {
  name                = "pool-secondary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  account_name        = azurerm_netapp_account.secondary.name
  service_level       = "Premium"
  size_in_tb          = 4
  tags                = local.tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-netapp-cross-region"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-netapp-cross-region"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-netapp-cross-region"
  target_resource_id         = azurerm_netapp_account.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

