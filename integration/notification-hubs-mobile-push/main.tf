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

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

# ---------------------------------------------------------------------------
# Log Analytics
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Notification Hub Namespace (Standard — required for routing rules, telemetry)
# ---------------------------------------------------------------------------

resource "azurerm_notification_hub_namespace" "main" {
  name                = "nhns-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  namespace_type      = "NotificationHub"
  sku_name            = var.sku_name
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Notification Hub (one per app / platform group)
# ---------------------------------------------------------------------------

resource "azurerm_notification_hub" "main" {
  name                = "nh-${var.project_name}-${var.environment}"
  namespace_name      = azurerm_notification_hub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  # Apple Push Notification Service (APNS) — sandbox token-based auth
  dynamic "apns_credential" {
    for_each = var.apns_key_id != "" ? [1] : []
    content {
      application_mode = var.apns_application_mode
      bundle_id        = var.apns_bundle_id
      key_id           = var.apns_key_id
      team_id          = var.apns_team_id
      token            = var.apns_token
    }
  }

  # Google Cloud Messaging / Firebase (FCM v1)
  dynamic "gcm_credential" {
    for_each = var.gcm_api_key != "" ? [1] : []
    content {
      api_key = var.gcm_api_key
    }
  }
}

# ---------------------------------------------------------------------------
# Service Bus Namespace (dead-letter / telemetry relay)
# ---------------------------------------------------------------------------

resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_servicebus_queue" "push_results" {
  name         = "push-results"
  namespace_id = azurerm_servicebus_namespace.main.id

  max_delivery_count                   = 5
  dead_lettering_on_message_expiration = true
  default_message_ttl                  = "P7D"
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "nhns_diag" {
  name                       = "diag-nhns-${local.resource_suffix}"
  target_resource_id         = azurerm_notification_hub_namespace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "OperationalLogs"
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

variable "sku_name" {
  description = "Notification Hubs namespace SKU: Free or Standard"
  type        = string
  default     = "Standard"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

# APNS credentials (leave empty to skip APNS configuration)
variable "apns_application_mode" {
  type    = string
  default = "Sandbox"
}

variable "apns_bundle_id" {
  type    = string
  default = ""
}

variable "apns_key_id" {
  type      = string
  default   = ""
  sensitive = true
}

variable "apns_team_id" {
  type    = string
  default = ""
}

variable "apns_token" {
  type      = string
  default   = ""
  sensitive = true
}

# FCM / GCM credentials (leave empty to skip GCM configuration)
variable "gcm_api_key" {
  type      = string
  default   = ""
  sensitive = true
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

output "notification_hub_namespace_name" {
  value = azurerm_notification_hub_namespace.main.name
}

output "notification_hub_name" {
  value = azurerm_notification_hub.main.name
}

output "service_bus_namespace_name" {
  value = azurerm_servicebus_namespace.main.name
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-notification-hubs-mobile-push"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

