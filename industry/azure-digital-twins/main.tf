terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  dt_name             = "dt-${var.project_name}-${var.environment}-${local.resource_suffix}"
  iothub_name         = "iot-${var.project_name}-${var.environment}-${local.resource_suffix}"
  eventhub_ns_name    = "evhns-${var.project_name}-${var.environment}-${local.resource_suffix}"
  eventhub_name       = "evh-digitaltwins-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  tsi_name            = "tsi-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "owner" {
  type    = string
  default = "IoT-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "iothub_sku" {
  type    = string
  default = "S1"
}

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# Log Analytics
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Azure Digital Twins instance
resource "azurerm_digital_twins_instance" "main" {
  name                = local.dt_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# IoT Hub for device telemetry ingestion
resource "azurerm_iothub" "main" {
  name                = local.iothub_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  sku {
    name     = var.iothub_sku
    capacity = 1
  }
}

# Event Hub Namespace for Digital Twins event routing
resource "azurerm_eventhub_namespace" "main" {
  name                = local.eventhub_ns_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  capacity            = 1
  tags                = local.common_tags
}

resource "azurerm_eventhub" "dt_events" {
  name                = local.eventhub_name
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 2
  message_retention   = 1
}

# Diagnostic settings for Digital Twins
resource "azurerm_monitor_diagnostic_setting" "dt_diag" {
  name                       = "diag-${local.dt_name}"
  target_resource_id         = azurerm_digital_twins_instance.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "DigitalTwinsOperation"
  }

  enabled_log {
    category = "EventRoutesOperation"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Diagnostic settings for IoT Hub
resource "azurerm_monitor_diagnostic_setting" "iothub_diag" {
  name                       = "diag-${local.iothub_name}"
  target_resource_id         = azurerm_iothub.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "Connections"
  }

  enabled_log {
    category = "DeviceTelemetry"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "digital_twins_id" {
  value = azurerm_digital_twins_instance.main.id
}

output "digital_twins_host" {
  value = azurerm_digital_twins_instance.main.host_name
}

output "iothub_id" {
  value = azurerm_iothub.main.id
}

output "eventhub_namespace_id" {
  value = azurerm_eventhub_namespace.main.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
