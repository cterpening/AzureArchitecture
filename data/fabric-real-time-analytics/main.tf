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

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "fabric-rta"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.workload}-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Event Hubs namespace for real-time ingestion
resource "azurerm_eventhub_namespace" "this" {
  name                = "evhns-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "Standard"
  capacity            = 2
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventhub" "this" {
  name                = "evh-realtime"
  namespace_name      = azurerm_eventhub_namespace.this.name
  resource_group_name = azurerm_resource_group.this.name
  partition_count     = 4
  message_retention   = 1
}

# Log Analytics workspace for diagnostics
resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "evhns" {
  name                       = "diag-evhns"
  target_resource_id         = azurerm_eventhub_namespace.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "ArchiveLogs"
  }

  enabled_log {
    category = "OperationalLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ADLS Gen2 storage for Fabric OneLake landing zone
resource "azurerm_storage_account" "this" {
  name                     = "stfabric${var.environment}"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = true
  tags                     = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_data_lake_gen2_filesystem" "this" {
  name               = "onelake"
  storage_account_id = azurerm_storage_account.this.id
}

resource "azurerm_monitor_diagnostic_setting" "storage" {
  name                       = "diag-storage"
  target_resource_id         = "${azurerm_storage_account.this.id}/blobServices/default"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "StorageRead"
  }

  enabled_log {
    category = "StorageWrite"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Microsoft Fabric capacity — use ARM template deployment (not yet in azurerm 3.x)
resource "azurerm_resource_group_template_deployment" "fabric_capacity" {
  name                = "fabric-capacity-deploy"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.Fabric/capacities"
        apiVersion = "2023-11-01"
        name       = "fabric-${var.workload}-${var.environment}"
        location   = var.location
        sku = {
          name = "F2"
          tier = "Fabric"
        }
        properties = {
          administration = {
            members = []
          }
        }
        tags = local.tags
      }
    ]
    outputs = {
      fabricCapacityId = {
        type  = "string"
        value = "[resourceId('Microsoft.Fabric/capacities', 'fabric-${var.workload}-${var.environment}')]"
      }
    }
  })
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "eventhub_namespace" {
  value = azurerm_eventhub_namespace.this.name
}

output "storage_account_name" {
  value = azurerm_storage_account.this.name
}
