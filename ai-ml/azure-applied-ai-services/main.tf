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
  default = "eastus2"
}

variable "environment" {
  type    = string
  default = "prod"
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
    Workload           = "applied-ai"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-applied-ai-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_cognitive_account" "language" {
  name                  = "lang-${var.environment}"
  location              = azurerm_resource_group.this.location
  resource_group_name   = azurerm_resource_group.this.name
  kind                  = "TextAnalytics"
  sku_name              = "S"
  custom_subdomain_name = "lang-${var.environment}"
  tags                  = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_cognitive_account" "vision" {
  name                  = "vision-${var.environment}"
  location              = azurerm_resource_group.this.location
  resource_group_name   = azurerm_resource_group.this.name
  kind                  = "ComputerVision"
  sku_name              = "S1"
  custom_subdomain_name = "vision-${var.environment}"
  tags                  = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-applied-ai-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "language" {
  name                       = "diag-language"
  target_resource_id         = azurerm_cognitive_account.language.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_diagnostic_setting" "vision" {
  name                       = "diag-vision"
  target_resource_id         = azurerm_cognitive_account.vision.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}



output "language_endpoint" {
  value = azurerm_cognitive_account.language.endpoint
}

output "vision_endpoint" {
  value = azurerm_cognitive_account.vision.endpoint
}
