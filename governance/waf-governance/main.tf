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
  default = "waf-governance"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.workload}-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Log Analytics — WAF assessment data aggregation
resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# Azure Monitor Action Group for WAF alerts
resource "azurerm_monitor_action_group" "waf" {
  name                = "ag-waf-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  short_name          = "wafag"
  tags                = local.tags
}

# Azure Policy assignment — Require tags on resource groups (CAF mandatory tags)
resource "azurerm_management_group_policy_assignment" "require_tags" {
  count                = 0 # Set to 1 when a management group ID is provided
  name                 = "require-caf-tags-${var.environment}"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/96670d01-0a4d-4649-9c89-2d3abc0a5025"
  management_group_id  = "/providers/Microsoft.Management/managementGroups/placeholder"
  location             = var.location
  description          = "Require CAF mandatory tags on all resource groups"

  identity {
    type = "SystemAssigned"
  }
}

# Azure Advisor — recommendations collected via Log Analytics
# (Advisor doesn't have a direct Terraform resource; diagnostics go through Monitor)
resource "azurerm_monitor_diagnostic_setting" "log_analytics_diagnostics" {
  name                       = "diag-${var.workload}-${var.environment}"
  target_resource_id         = azurerm_log_analytics_workspace.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  metric {
    category = "AllMetrics"
  }
}
