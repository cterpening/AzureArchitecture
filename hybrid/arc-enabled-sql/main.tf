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
  description = "Azure region for Arc control plane resources"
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
  default     = "arc-sql"
}

variable "owner" {
  description = "Owner email"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-HYBRID-002"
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
    DataClassification = "Confidential"
  }
  prefix = "arc-sql-${var.environment}"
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
# Arc-enabled SQL Server is onboarded from on-premises
# via the Arc agent. Azure resources represent the control plane:
# - Resource group to hold projected Arc resources
# - Log Analytics for SQL assessment / Defender for SQL
# - Azure Policy assignments via ARM template
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Azure Policy Initiative for Arc SQL Server assessment
# (deployed via ARM template — Policy.assignments API)
# ---------------------------------------------------------------------------
resource "azurerm_resource_group_template_deployment" "arc_sql_policy" {
  name                = "deploy-arc-sql-policy"
  resource_group_name = azurerm_resource_group.rg.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.Authorization/policyAssignments"
        apiVersion = "2022-06-01"
        name       = "arc-sql-assessment-${var.environment}"
        properties = {
          displayName        = "Arc SQL Server - Enable SQL Assessment"
          policyDefinitionId = "/providers/Microsoft.Authorization/policyDefinitions/f91991d1-5383-4c95-8ee5-5ac423dd8bb1"
          parameters         = {}
        }
      }
    ]
  })
}

# ---------------------------------------------------------------------------
# Defender for SQL plan (server-level) via ARM template
# ---------------------------------------------------------------------------
resource "azurerm_resource_group_template_deployment" "defender_sql" {
  name                = "deploy-defender-sql"
  resource_group_name = azurerm_resource_group.rg.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.Security/serverVulnerabilityAssessments"
        apiVersion = "2020-01-01"
        name       = "default"
        properties = {}
      }
    ]
  })
}

# ---------------------------------------------------------------------------
# Storage Account for Arc SQL assessment exports
# ---------------------------------------------------------------------------
resource "azurerm_storage_account" "assessment" {
  name                     = "st${replace(local.prefix, "-", "")}assess"
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_storage_container" "results" {
  name                  = "sql-assessment-results"
  storage_account_name  = azurerm_storage_account.assessment.name
  container_access_type = "private"
}

# ---------------------------------------------------------------------------
# Key Vault for Arc SQL Server secrets / certificates
# ---------------------------------------------------------------------------
data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "kv" {
  name                       = "kv-${local.prefix}"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.rg.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  tags = local.tags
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

output "key_vault_uri" {
  value = azurerm_key_vault.kv.vault_uri
}

output "assessment_storage_account" {
  value = azurerm_storage_account.assessment.name
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-arc-enabled-sql"
  target_resource_id         = azurerm_arc_machine.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

