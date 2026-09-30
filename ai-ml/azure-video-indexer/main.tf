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

resource "azurerm_resource_group" "this" {
  name     = "rg-videoindexer-${var.environment}"
  location = var.location
  tags     = local.tags
}

variable "location" {
  type    = string
  default = "eastus2"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "owner" {
  type    = string
  default = "media-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-MEDIA-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "videoindexer"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

# Video Indexer uses azurerm_video_analyzer — not available in 3.x
# Use ARM template deployment
resource "azurerm_resource_group_template_deployment" "video_indexer" {
  name                = "video-indexer-deployment"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.VideoIndexer/accounts"
        apiVersion = "2024-01-01"
        name       = "vi-${var.environment}"
        location   = var.location
        identity = {
          type = "SystemAssigned"
        }
        properties = {
          tenantId = "[subscription().tenantId]"
        }
        tags = local.tags
      }
    ]
  })
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "video_indexer_deployment_id" {
  value = azurerm_resource_group_template_deployment.video_indexer.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-videoindexer-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-videoindexer-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-rg-activity"
  target_resource_id         = azurerm_resource_group.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }
}
