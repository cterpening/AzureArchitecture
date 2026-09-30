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
  name     = "rg-fwmgr-${var.environment}"
  location = var.location
  tags     = local.tags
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
  default = "network-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-NET-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "fwmgr"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

# Firewall Manager manages firewall policies centrally
# Create a firewall policy
resource "azurerm_firewall_policy" "this" {
  name                = "fwpol-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "Premium"
  tags                = local.tags

  threat_intelligence_mode = "Alert"

  insights {
    enabled                            = true
    default_log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id
  }
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-fwmgr-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "firewall_policy_id" {
  value = azurerm_firewall_policy.this.id
}
output "log_workspace_id" {
  value = azurerm_log_analytics_workspace.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-firewall-manager"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-firewall-manager"
  target_resource_id         = azurerm_firewall.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

