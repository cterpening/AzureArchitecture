terraform {
  required_version = ">= 1.3.0"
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

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------
variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "workload" {
  description = "Workload name"
  type        = string
  default     = "event-grid-mqtt"
}

variable "owner" {
  description = "Owner email"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-IOT-001"
}

# ---------------------------------------------------------------------------
# Locals
# ---------------------------------------------------------------------------
locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
  prefix = "eg-mqtt-${var.environment}"
}

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "rg" {
  name     = "rg-${local.prefix}"
  location = var.location
  tags     = local.tags
}

# ---------------------------------------------------------------------------
# Event Grid Namespace via ARM template deployment
# (azurerm_eventgrid_namespace not in provider 3.x)
# ---------------------------------------------------------------------------
resource "azurerm_resource_group_template_deployment" "eventgrid_namespace" {
  name                = "deploy-eventgrid-namespace"
  resource_group_name = azurerm_resource_group.rg.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.EventGrid/namespaces"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}"
        location   = var.location
        identity = {
          type = "SystemAssigned"
        }
        tags = local.tags
        properties = {
          topicSpacesConfiguration = {
            state                                      = "Enabled"
            maximumSessionExpiryInHours                = 24
            maximumClientSessionsPerAuthenticationName = 5
            routeTopicResourceId                       = "[concat(resourceGroup().id, '/providers/Microsoft.EventGrid/namespaces/evgns-${local.prefix}/topics/topic-${local.prefix}-telemetry')]"
          }
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/clientGroups"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/cg-devices"
        dependsOn  = ["[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"]
        properties = {
          description = "IoT device client group"
          query       = "attributes.type IN ['sensor', 'gateway', 'actuator']"
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/topicSpaces"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/ts-device-publish"
        dependsOn  = ["[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"]
        properties = {
          description    = "Device telemetry publishing topic space"
          topicTemplates = ["devices/$${client.authenticationName}/telemetry/#"]
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/topicSpaces"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/ts-device-subscribe"
        dependsOn  = ["[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"]
        properties = {
          description    = "Device command subscription topic space"
          topicTemplates = ["devices/$${client.authenticationName}/commands/#"]
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/permissionBindings"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/pb-devices-publish"
        dependsOn = [
          "[resourceId('Microsoft.EventGrid/namespaces/clientGroups', 'evgns-${local.prefix}', 'cg-devices')]",
          "[resourceId('Microsoft.EventGrid/namespaces/topicSpaces', 'evgns-${local.prefix}', 'ts-device-publish')]"
        ]
        properties = {
          clientGroupName = "cg-devices"
          topicSpaceName  = "ts-device-publish"
          permission      = "Publisher"
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/permissionBindings"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/pb-devices-subscribe"
        dependsOn = [
          "[resourceId('Microsoft.EventGrid/namespaces/clientGroups', 'evgns-${local.prefix}', 'cg-devices')]",
          "[resourceId('Microsoft.EventGrid/namespaces/topicSpaces', 'evgns-${local.prefix}', 'ts-device-subscribe')]"
        ]
        properties = {
          clientGroupName = "cg-devices"
          topicSpaceName  = "ts-device-subscribe"
          permission      = "Subscriber"
        }
      }
    ]
    outputs = {
      namespaceId = {
        type  = "string"
        value = "[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"
      }
    }
  })
}

# ---------------------------------------------------------------------------
# Event Hubs Namespace (downstream MQTT event processing)
# ---------------------------------------------------------------------------
resource "azurerm_eventhub_namespace" "ehn" {
  name                = "evhns-${local.prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Standard"
  capacity            = 1
  tags                = local.tags
}

resource "azurerm_eventhub" "telemetry" {
  name                = "evh-telemetry"
  namespace_name      = azurerm_eventhub_namespace.ehn.name
  resource_group_name = azurerm_resource_group.rg.name
  partition_count     = 4
  message_retention   = 1
}

# ---------------------------------------------------------------------------
# Log Analytics Workspace
# ---------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "law" {
  name                = "law-${local.prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "eventgrid_namespace_id" {
  value = jsondecode(azurerm_resource_group_template_deployment.eventgrid_namespace.output_content).namespaceId.value
}

output "eventhub_namespace_id" {
  value = azurerm_eventhub_namespace.ehn.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-event-grid-mqtt"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-event-grid-mqtt"
  target_resource_id         = azurerm_eventgrid_namespace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

