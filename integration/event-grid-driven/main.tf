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
  features {}
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Event Grid Custom Topic (orders)
# ---------------------------------------------------------------------------

resource "azurerm_eventgrid_topic" "orders" {
  name                = "evgt-orders-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# ---------------------------------------------------------------------------
# Event Grid Domain (topic fan-out)
# ---------------------------------------------------------------------------

resource "azurerm_eventgrid_domain" "main" {
  name                = "evgd-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# Domain topic
resource "azurerm_eventgrid_domain_topic" "inventory" {
  name                = "inventory"
  domain_name         = azurerm_eventgrid_domain.main.name
  resource_group_name = azurerm_resource_group.main.name
}

# ---------------------------------------------------------------------------
# Service Bus — event handler destination
# ---------------------------------------------------------------------------

resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_queue" "inventory_updates" {
  name         = "inventory-updates"
  namespace_id = azurerm_servicebus_namespace.main.id
}

# Event Grid → Service Bus subscription (delivery)
resource "azurerm_eventgrid_event_subscription" "domain_to_sb" {
  name  = "evgs-inventory-sb"
  scope = azurerm_eventgrid_domain.main.id

  service_bus_queue_endpoint_id = azurerm_servicebus_queue.inventory_updates.id

  included_event_types = ["inventory.updated", "inventory.low"]

  retry_policy {
    max_delivery_attempts = 30
    event_time_to_live    = 1440
  }
}

# RBAC — Event Grid Domain MI → Service Bus Data Sender
resource "azurerm_role_assignment" "evg_sb_sender" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = azurerm_eventgrid_domain.main.identity[0].principal_id
}

# ---------------------------------------------------------------------------
# Azure Function App (dead-letter processor)
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "func" {
  name                     = "stfunc${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_service_plan" "func" {
  name                = "asp-func-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = "Y1"
  tags                = local.common_tags
}

resource "azurerm_linux_function_app" "dlq" {
  name                       = "func-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  service_plan_id            = azurerm_service_plan.func.id
  storage_account_name       = azurerm_storage_account.func.name
  storage_account_access_key = azurerm_storage_account.func.primary_access_key
  tags                       = local.common_tags

  site_config {
    application_stack {
      node_version = "18"
    }
  }

  app_settings = {
    FUNCTIONS_WORKER_RUNTIME     = "node"
    SERVICEBUS_CONNECTION_STRING = azurerm_servicebus_namespace.main.default_primary_connection_string
  }

  identity {
    type = "SystemAssigned"
  }
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "evgd_diag" {
  name                       = "diag-evgd-${local.resource_suffix}"
  target_resource_id         = azurerm_eventgrid_domain.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "DeliveryFailures"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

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

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "event_grid_topic_endpoint" {
  value = azurerm_eventgrid_topic.orders.endpoint
}

output "event_grid_domain_endpoint" {
  value = azurerm_eventgrid_domain.main.endpoint
}

output "service_bus_namespace_name" {
  value = azurerm_servicebus_namespace.main.name
}

output "function_app_name" {
  value = azurerm_linux_function_app.dlq.name
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
