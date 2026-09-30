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
  default = "iot-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-IOT-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "digital-twins"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-adt-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_digital_twins_instance" "this" {
  name                = "adt-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventhub_namespace" "this" {
  name                = "evhns-adt-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_eventhub" "this" {
  name                = "evh-adt-events"
  namespace_name      = azurerm_eventhub_namespace.this.name
  resource_group_name = azurerm_resource_group.this.name
  partition_count     = 2
  message_retention   = 1
}

output "adt_hostname" {
  value = azurerm_digital_twins_instance.this.host_name
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-digital-twins"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-digital-twins"
  target_resource_id         = azurerm_digital_twins_instance.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

