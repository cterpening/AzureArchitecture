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
  description = "Azure region"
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
  default     = "communication-services"
}

variable "owner" {
  description = "Owner email"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-COMM-001"
}

# ---------------------------------------------------------------------------
# Local values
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
  prefix = "acs-${var.environment}"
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
# Azure Communication Services
# ---------------------------------------------------------------------------
resource "azurerm_communication_service" "acs" {
  name                = "acs-${local.prefix}"
  resource_group_name = azurerm_resource_group.rg.name
  data_location       = "United States"
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Email Communication Service
# ---------------------------------------------------------------------------
resource "azurerm_email_communication_service" "email" {
  name                = "email-${local.prefix}"
  resource_group_name = azurerm_resource_group.rg.name
  data_location       = "United States"
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Email Communication Service Domain (Azure-managed)
# ---------------------------------------------------------------------------
resource "azurerm_email_communication_service_domain" "domain" {
  name              = "AzureManagedDomain"
  email_service_id  = azurerm_email_communication_service.email.id
  domain_management = "AzureManaged"
  tags              = local.tags
}

# ---------------------------------------------------------------------------
# Storage Account (for call recording / file sharing)
# ---------------------------------------------------------------------------
resource "azurerm_storage_account" "storage" {
  name                     = "st${replace(local.prefix, "-", "")}acs"
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Event Grid System Topic for ACS events
# ---------------------------------------------------------------------------
resource "azurerm_eventgrid_system_topic" "acs_events" {
  name                   = "evgt-${local.prefix}-acs"
  location               = "global"
  resource_group_name    = azurerm_resource_group.rg.name
  source_arm_resource_id = azurerm_communication_service.acs.id
  topic_type             = "Microsoft.Communication.CommunicationServices"
  tags                   = local.tags
}

# ---------------------------------------------------------------------------
# Log Analytics Workspace
# ---------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "law" {
  name                = "law-${local.prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "acs_connection_string" {
  value     = azurerm_communication_service.acs.primary_connection_string
  sensitive = true
}

output "email_service_id" {
  value = azurerm_email_communication_service.email.id
}

output "managed_domain_sender" {
  value = azurerm_email_communication_service_domain.domain.from_sender_domain
}

output "storage_account_name" {
  value = azurerm_storage_account.storage.name
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-communication-services"
  target_resource_id         = azurerm_communication_service.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

