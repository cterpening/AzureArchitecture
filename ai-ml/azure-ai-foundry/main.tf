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
  default = "ai-foundry"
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

resource "azurerm_storage_account" "this" {
  name                     = "staifoundry${var.environment}"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = local.tags
}

resource "azurerm_key_vault" "this" {
  name                = "kv-ai-foundry-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku_name            = "standard"
  tenant_id           = "00000000-0000-0000-0000-000000000000"
  tags                = local.tags
}

resource "azurerm_application_insights" "this" {
  name                = "appi-ai-foundry-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  application_type    = "web"
  tags                = local.tags
}

# Azure AI Foundry Hub — kind "Hub" not available in azurerm 3.x
# Use ARM template deployment for hub + project
resource "azurerm_resource_group_template_deployment" "ai_foundry_hub" {
  name                = "ai-foundry-hub"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.MachineLearningServices/workspaces"
        apiVersion = "2024-01-01-preview"
        name       = "mlw-hub-${var.workload}-${var.environment}"
        location   = var.location
        tags       = local.tags
        kind       = "Hub"
        identity = {
          type = "SystemAssigned"
        }
        properties = {
          storageAccount      = azurerm_storage_account.this.id
          keyVault            = azurerm_key_vault.this.id
          applicationInsights = azurerm_application_insights.this.id
        }
      },
      {
        type       = "Microsoft.MachineLearningServices/workspaces"
        apiVersion = "2024-01-01-preview"
        name       = "mlw-proj-${var.workload}-${var.environment}"
        location   = var.location
        tags       = local.tags
        kind       = "Project"
        identity = {
          type = "SystemAssigned"
        }
        dependsOn = [
          "[resourceId('Microsoft.MachineLearningServices/workspaces', 'mlw-hub-${var.workload}-${var.environment}')]"
        ]
        properties = {
          hubResourceId = "[resourceId('Microsoft.MachineLearningServices/workspaces', 'mlw-hub-${var.workload}-${var.environment}')]"
        }
      }
    ]
    outputs = {}
  })
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "storage" {
  name                       = "diag-storage"
  target_resource_id         = azurerm_storage_account.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "Transaction"
    enabled  = true
  }
}
