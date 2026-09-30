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
  features {}
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# DDoS Protection Plan
# ---------------------------------------------------------------------------

resource "azurerm_network_ddos_protection_plan" "main" {
  name                = "ddos-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Protected VNet (DDoS plan attached)
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network" "protected" {
  name                = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_cidr]
  tags                = local.common_tags

  ddos_protection_plan {
    id     = azurerm_network_ddos_protection_plan.main.id
    enable = true
  }
}

resource "azurerm_subnet" "web" {
  name                 = "snet-web"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.protected.name
  address_prefixes     = [var.web_subnet_cidr]
}

resource "azurerm_subnet" "app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.protected.name
  address_prefixes     = [var.app_subnet_cidr]
}

# ---------------------------------------------------------------------------
# Public IP (DDoS-protected standard SKU)
# ---------------------------------------------------------------------------

resource "azurerm_public_ip" "web" {
  name                = "pip-web-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# DDoS Alert — attack metric
# ---------------------------------------------------------------------------

resource "azurerm_monitor_metric_alert" "ddos_attack" {
  name                = "alert-ddos-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_public_ip.web.id]
  description         = "DDoS attack detected on protected public IP"
  severity            = 1

  criteria {
    metric_namespace = "Microsoft.Network/publicIPAddresses"
    metric_name      = "IfUnderDDoSAttack"
    aggregation      = "Maximum"
    operator         = "GreaterThan"
    threshold        = 0
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }
}

resource "azurerm_monitor_action_group" "main" {
  name                = "ag-ddos-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "ddosalerter"
  tags                = local.common_tags

  email_receiver {
    name          = "ops-team"
    email_address = var.alert_email
  }
}

# ---------------------------------------------------------------------------
# Diagnostic settings on Public IP
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "pip_diag" {
  name                       = "diag-pip-${local.resource_suffix}"
  target_resource_id         = azurerm_public_ip.web.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "DDoSProtectionNotifications"
  }

  enabled_log {
    category = "DDoSMitigationFlowLogs"
  }

  enabled_log {
    category = "DDoSMitigationReports"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 14 chars."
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

variable "vnet_cidr" {
  description = "Address space for the protected VNet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "web_subnet_cidr" {
  description = "Web tier subnet CIDR"
  type        = string
  default     = "10.0.1.0/24"
}

variable "app_subnet_cidr" {
  description = "Application tier subnet CIDR"
  type        = string
  default     = "10.0.2.0/24"
}

variable "alert_email" {
  description = "Email address for DDoS attack alerts"
  type        = string
  default     = "ops-team@example.com"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "ddos_protection_plan_id" {
  value = azurerm_network_ddos_protection_plan.main.id
}

output "protected_vnet_id" {
  value = azurerm_virtual_network.protected.id
}

output "web_public_ip" {
  value = azurerm_public_ip.web.ip_address
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-ddos-protection"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}
