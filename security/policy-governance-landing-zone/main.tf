terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

data "azurerm_client_config" "current" {}
data "azurerm_subscription" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Infrastructure"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# Log Analytics for policy compliance events
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Custom Policy Definition — enforce mandatory tags
resource "azurerm_policy_definition" "require_tags" {
  name         = "require-mandatory-caf-tags-${local.resource_suffix}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Require mandatory CAF tags on resources"
  description  = "Denies creation of resources missing mandatory CAF tags: Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification"

  metadata = jsonencode({
    category = "Tags"
    version  = "1.0.0"
  })

  policy_rule = jsonencode({
    if = {
      anyOf = [
        { field = "tags['Environment']", exists = "false" },
        { field = "tags['Workload']", exists = "false" },
        { field = "tags['ManagedBy']", exists = "false" },
        { field = "tags['Owner']", exists = "false" },
        { field = "tags['CostCenter']", exists = "false" },
        { field = "tags['DataClassification']", exists = "false" }
      ]
    }
    then = {
      effect = "Deny"
    }
  })
}

# Custom Policy Definition — allowed locations
resource "azurerm_policy_definition" "allowed_locations" {
  name         = "allowed-locations-${local.resource_suffix}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Restrict resource deployment to approved regions"
  description  = "Denies deployment to regions not in the approved allow-list"

  metadata = jsonencode({
    category = "General"
    version  = "1.0.0"
  })

  parameters = jsonencode({
    allowedLocations = {
      type         = "Array"
      metadata     = { displayName = "Allowed Locations" }
      defaultValue = ["eastus", "eastus2", "westeurope", "northeurope"]
    }
  })

  policy_rule = jsonencode({
    if = {
      not = {
        field = "location"
        in    = "[parameters('allowedLocations')]"
      }
    }
    then = {
      effect = "Deny"
    }
  })
}

# Policy Initiative (Set) — CAF Baseline Governance
resource "azurerm_policy_set_definition" "caf_baseline" {
  name         = "caf-baseline-governance-${local.resource_suffix}"
  policy_type  = "Custom"
  display_name = "CAF Baseline Governance Initiative"
  description  = "Combines mandatory tag enforcement and location restriction"

  metadata = jsonencode({
    category = "Governance"
    version  = "1.0.0"
  })

  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.require_tags.id
    reference_id         = "require-caf-tags"
  }

  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.allowed_locations.id
    reference_id         = "restrict-locations"

    parameter_values = jsonencode({
      allowedLocations = {
        value = ["eastus", "eastus2", "westeurope", "northeurope"]
      }
    })
  }
}

# Assign the initiative at the resource group scope
resource "azurerm_resource_group_policy_assignment" "caf_baseline" {
  name                 = "caf-baseline-assign-${local.resource_suffix}"
  resource_group_id    = azurerm_resource_group.main.id
  policy_definition_id = azurerm_policy_set_definition.caf_baseline.id
  display_name         = "CAF Baseline Governance — ${var.project_name}"
  description          = "Enforces mandatory CAF tags and approved Azure regions"
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "policy_set_id" {
  value = azurerm_policy_set_definition.caf_baseline.id
}

output "require_tags_policy_id" {
  value = azurerm_policy_definition.require_tags.id
}

output "allowed_locations_policy_id" {
  value = azurerm_policy_definition.allowed_locations.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-policy-governance-landing-zone"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-policy-governance-landing-zone"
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

