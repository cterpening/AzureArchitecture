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
  name     = "rg-streamanalytics-${var.environment}"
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
  default = "data-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-DATA-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "streamanalytics"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_stream_analytics_job" "this" {
  name                                     = "asa-${var.environment}"
  resource_group_name                      = azurerm_resource_group.this.name
  location                                 = azurerm_resource_group.this.location
  compatibility_level                      = "1.2"
  data_locale                              = "en-US"
  events_out_of_order_policy               = "Adjust"
  output_error_policy                      = "Stop"
  events_out_of_order_max_delay_in_seconds = 50
  streaming_units                          = 3
  tags                                     = local.tags

  transformation_query = <<-QUERY
    SELECT *
    INTO [output]
    FROM [input]
  QUERY
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "stream_analytics_job_id" {
  value = azurerm_stream_analytics_job.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-stream-analytics"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-stream-analytics"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-stream-analytics"
  target_resource_id         = azurerm_stream_analytics_job.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

