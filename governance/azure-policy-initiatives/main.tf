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
  default = "CC-GOV-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "policy-initiatives"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-policy-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_policy_definition" "require_tags" {
  name         = "require-mandatory-tags-${var.environment}"
  policy_type  = "Custom"
  mode         = "All"
  display_name = "Require Mandatory CAF Tags"

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "tags['Environment']", exists = "false" },
        { field = "tags['Workload']", exists = "false" }
      ]
    }
    then = {
      effect = "deny"
    }
  })
}

resource "azurerm_policy_set_definition" "caf_initiative" {
  name         = "caf-baseline-${var.environment}"
  policy_type  = "Custom"
  display_name = "CAF Baseline Initiative"

  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.require_tags.id
    reference_id         = "require-tags"
  }
}

output "initiative_id" {
  value = azurerm_policy_set_definition.caf_initiative.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-policy-initiatives"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-policy-initiatives"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-policy-initiatives"
  target_resource_id         = azurerm_policy_set_definition.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

