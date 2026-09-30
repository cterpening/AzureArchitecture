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

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------
variable "location" {
  description = "Azure region for resource deployment"
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "workload" {
  description = "Workload name"
  type        = string
  default     = "defender-cloud"
}

variable "owner" {
  description = "Owner email"
  type        = string
  default     = "security-team@example.com"
}

variable "cost_center" {
  description = "Cost center"
  type        = string
  default     = "CC-SEC-001"
}

# ---------------------------------------------------------------------------
# Locals
# ---------------------------------------------------------------------------
locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
  prefix = "dfc-${var.environment}"
}

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "rg" {
  name     = "rg-${local.prefix}"
  location = var.location
  tags     = local.tags
}

# ---------------------------------------------------------------------------
# Log Analytics Workspace (Security Center workspace)
# ---------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "law" {
  name                = "law-${local.prefix}-security"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Microsoft Defender for Cloud — Pricing Tiers
# ---------------------------------------------------------------------------
resource "azurerm_security_center_subscription_pricing" "defender_vms" {
  tier          = "Standard"
  resource_type = "VirtualMachines"
}

resource "azurerm_security_center_subscription_pricing" "defender_sql" {
  tier          = "Standard"
  resource_type = "SqlServers"
}

resource "azurerm_security_center_subscription_pricing" "defender_storage" {
  tier          = "Standard"
  resource_type = "StorageAccounts"
}

resource "azurerm_security_center_subscription_pricing" "defender_containers" {
  tier          = "Standard"
  resource_type = "Containers"
}

resource "azurerm_security_center_subscription_pricing" "defender_keyvault" {
  tier          = "Standard"
  resource_type = "KeyVaults"
}

resource "azurerm_security_center_subscription_pricing" "defender_arm" {
  tier          = "Standard"
  resource_type = "Arm"
}

# ---------------------------------------------------------------------------
# Security Center Workspace (associate Log Analytics)
# ---------------------------------------------------------------------------
resource "azurerm_security_center_workspace" "sc_workspace" {
  scope        = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  workspace_id = azurerm_log_analytics_workspace.law.id
}

data "azurerm_client_config" "current" {}

# ---------------------------------------------------------------------------
# Security Center Contact
# ---------------------------------------------------------------------------
resource "azurerm_security_center_contact" "contact" {
  email               = var.owner
  alert_notifications = true
  alerts_to_admins    = true
}

# ---------------------------------------------------------------------------
# Azure Policy Initiative: Azure Security Benchmark
# ---------------------------------------------------------------------------
resource "azurerm_subscription_policy_assignment" "asb" {
  name                 = "asb-${var.environment}"
  display_name         = "Azure Security Benchmark"
  policy_definition_id = "/providers/Microsoft.Authorization/policySetDefinitions/1f3afdf9-d0c9-4c3d-847f-89da613e70a8"
  subscription_id      = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"

  identity {
    type = "SystemAssigned"
  }

  location = var.location
}

# ---------------------------------------------------------------------------
# Azure Policy: Require tags on resource groups
# ---------------------------------------------------------------------------
resource "azurerm_subscription_policy_assignment" "require_tags" {
  name                 = "require-tags-${var.environment}"
  display_name         = "Require mandatory tags on resource groups"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/96670d01-0a4d-4649-9c89-2d3abc0a5025"
  subscription_id      = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  location             = var.location

  identity {
    type = "SystemAssigned"
  }

  parameters = jsonencode({
    tagName = {
      value = "Environment"
    }
  })
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.law.id
}

output "security_center_workspace_id" {
  value = azurerm_security_center_workspace.sc_workspace.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-defender-for-cloud"
  target_resource_id         = azurerm_security_center_subscription_pricing.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

