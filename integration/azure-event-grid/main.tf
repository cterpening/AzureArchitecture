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
  name     = "rg-eventgrid-${var.environment}"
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
  default = "platform-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-INT-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "eventgrid"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_eventgrid_topic" "this" {
  name                = "egt-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_storage_account" "this" {
  name                     = "stevtgrid${var.environment}${substr(md5(var.environment), 0, 6)}"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_queue" "this" {
  name                 = "eventgrid-queue"
  storage_account_name = azurerm_storage_account.this.name
}

resource "azurerm_eventgrid_event_subscription" "this" {
  name  = "sub-storage-queue"
  scope = azurerm_eventgrid_topic.this.id

  storage_queue_endpoint {
    storage_account_id = azurerm_storage_account.this.id
    queue_name         = azurerm_storage_queue.this.name
  }
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "eventgrid_topic_id" {
  value = azurerm_eventgrid_topic.this.id
}
output "eventgrid_topic_endpoint" {
  value = azurerm_eventgrid_topic.this.endpoint
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-event-grid"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-event-grid"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-event-grid"
  target_resource_id         = azurerm_eventgrid_domain.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

