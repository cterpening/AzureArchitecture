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
  name     = "rg-docintell-${var.environment}"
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
  default = "ai-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-AI-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "docintell"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_cognitive_account" "this" {
  name                = "cog-docintell-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  kind                = "FormRecognizer"
  sku_name            = "S0"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-docintell-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-main"
  target_resource_id         = azurerm_cognitive_account.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}



output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "cognitive_account_id" {
  value = azurerm_cognitive_account.this.id
}
output "cognitive_account_endpoint" {
  value = azurerm_cognitive_account.this.endpoint
}
output "principal_id" {
  value = azurerm_cognitive_account.this.identity[0].principal_id
}
