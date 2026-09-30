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
  default = "governance-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-GOV-002"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "tags-governance"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-tags-gov-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_policy_definition" "inherit_rg_tags" {
  name         = "inherit-rg-tags-${var.environment}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Inherit Resource Group Tags"

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "tags['Environment']", exists = "false" }
      ]
    }
    then = {
      effect = "modify"
      details = {
        roleDefinitionIds = [
          "/providers/microsoft.authorization/roleDefinitions/b24988ac-6180-42a0-ab88-20f7382dd24c"
        ]
        operations = [
          {
            operation = "addOrReplace"
            field     = "tags['Environment']"
            value     = "[resourceGroup().tags['Environment']]"
          }
        ]
      }
    }
  })
}

output "policy_id" {
  value = azurerm_policy_definition.inherit_rg_tags.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-tags-governance"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-tags-governance"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-tags-governance"
  target_resource_id         = azurerm_policy_assignment.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

