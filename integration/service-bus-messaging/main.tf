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
    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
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
  sb_namespace_name   = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  key_vault_name      = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  identity_name       = "id-${var.project_name}-${var.environment}-${local.resource_suffix}"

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
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional resource name suffix"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Extra tags"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Owner tag"
  type        = string
  default     = "Integration-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Integration"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
}

variable "service_bus_sku" {
  description = "Service Bus namespace SKU (Standard or Premium)"
  type        = string
  default     = "Standard"
  validation {
    condition     = contains(["Standard", "Premium"], var.service_bus_sku)
    error_message = "Must be Standard or Premium."
  }
}

variable "queues" {
  description = "Map of queues to create"
  type = map(object({
    max_size_in_megabytes = number
    default_message_ttl   = string
    enable_dead_lettering = bool
  }))
  default = {
    orders = {
      max_size_in_megabytes = 1024
      default_message_ttl   = "P14D"
      enable_dead_lettering = true
    }
    notifications = {
      max_size_in_megabytes = 1024
      default_message_ttl   = "P7D"
      enable_dead_lettering = true
    }
  }
}

variable "topics" {
  description = "Map of topics (only available on Standard/Premium)"
  type = map(object({
    max_size_in_megabytes = number
    subscriptions         = list(string)
  }))
  default = {
    events = {
      max_size_in_megabytes = 1024
      subscriptions         = ["consumer-a", "consumer-b"]
    }
  }
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = local.identity_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  tags                       = local.common_tags

  network_acls {
    default_action = "Allow"
    bypass         = "AzureServices"
  }
}

resource "azurerm_servicebus_namespace" "main" {
  name                = local.sb_namespace_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.service_bus_sku
  tags                = local.common_tags
}

resource "azurerm_servicebus_queue" "queues" {
  for_each     = var.queues
  name         = each.key
  namespace_id = azurerm_servicebus_namespace.main.id

  max_size_in_megabytes                = each.value.max_size_in_megabytes
  default_message_ttl                  = each.value.default_message_ttl
  dead_lettering_on_message_expiration = each.value.enable_dead_lettering
}

resource "azurerm_servicebus_topic" "topics" {
  for_each     = var.topics
  name         = each.key
  namespace_id = azurerm_servicebus_namespace.main.id

  max_size_in_megabytes = each.value.max_size_in_megabytes
}

resource "azurerm_servicebus_subscription" "subs" {
  for_each = {
    for pair in flatten([
      for topic_key, topic in var.topics : [
        for sub in topic.subscriptions : {
          key       = "${topic_key}/${sub}"
          topic_key = topic_key
          sub_name  = sub
        }
      ]
    ]) : pair.key => pair
  }
  name               = each.value.sub_name
  topic_id           = azurerm_servicebus_topic.topics[each.value.topic_key].id
  max_delivery_count = 10
}

resource "azurerm_role_assignment" "identity_sb_sender" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_role_assignment" "identity_sb_receiver" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_monitor_diagnostic_setting" "sb" {
  name                       = "diag-sb-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_servicebus_namespace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "OperationalLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "service_bus_endpoint" {
  value = azurerm_servicebus_namespace.main.endpoint
}

output "identity_client_id" {
  value = azurerm_user_assigned_identity.main.client_id
}
