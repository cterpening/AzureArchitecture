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

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  sentinel_law_name   = "law-sentinel-${var.project_name}-${local.resource_suffix}"
  automation_name     = "auto-sentinel-${var.project_name}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Restricted"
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
  default = "Security-Team"
}

variable "cost_center" {
  type    = string
  default = "Security"
}

variable "log_retention_days" {
  type    = number
  default = 90
  validation {
    condition     = var.log_retention_days >= 30
    error_message = "Sentinel workspaces should retain logs for at least 30 days."
  }
}

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# Dedicated Log Analytics Workspace for Sentinel
resource "azurerm_log_analytics_workspace" "sentinel" {
  name                = local.sentinel_law_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Onboard Microsoft Sentinel onto the workspace
resource "azurerm_sentinel_log_analytics_workspace_onboarding" "main" {
  workspace_id = azurerm_log_analytics_workspace.sentinel.id
}

# Sentinel Analytics Rule — detect brute force sign-in
resource "azurerm_sentinel_alert_rule_scheduled" "brute_force" {
  name                       = "rule-brute-force-signins"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.sentinel.id
  display_name               = "Brute Force Sign-in Attempt Detected"
  severity                   = "High"
  enabled                    = true
  query_frequency            = "PT1H"
  query_period               = "PT1H"

  query = <<-EOT
    SigninLogs
    | where ResultType != "0"
    | summarize FailedAttempts = count() by UserPrincipalName, IPAddress, bin(TimeGenerated, 1h)
    | where FailedAttempts > 10
  EOT

  trigger_operator  = "GreaterThan"
  trigger_threshold = 0

  suppression_enabled  = false
  suppression_duration = "PT1H"

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

# Sentinel Watchlist — Trusted IP ranges
resource "azurerm_sentinel_watchlist" "trusted_ips" {
  name                       = "TrustedIPRanges"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.sentinel.id
  display_name               = "Trusted IP Ranges"
  item_search_key            = "IPRange"

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

# Azure Automation Account — Sentinel playbook orchestration
resource "azurerm_automation_account" "main" {
  name                = local.automation_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "Basic"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "sentinel_workspace_id" {
  value = azurerm_log_analytics_workspace.sentinel.id
}

output "sentinel_workspace_name" {
  value = azurerm_log_analytics_workspace.sentinel.name
}

output "automation_account_id" {
  value = azurerm_automation_account.main.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-sentinel-siem"
  target_resource_id         = azurerm_log_analytics_workspace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

