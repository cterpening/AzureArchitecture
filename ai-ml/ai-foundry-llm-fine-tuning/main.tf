terraform {
  required_version = ">= 1.3"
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
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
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
  suffix           = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  rg_name          = "rg-${var.project_name}-${var.environment}-${local.suffix}"
  hub_name         = "aihub-${var.project_name}-${var.environment}-${local.suffix}"
  project_name_res = "aiproj-${var.project_name}-${var.environment}-${local.suffix}"
  storage_name     = "st${var.project_name}${local.suffix}"
  acr_name         = "acr${var.project_name}${local.suffix}"
  kv_name          = "kv-${var.project_name}-${var.environment}-${local.suffix}"
  log_name         = "log-${var.project_name}-${var.environment}-${local.suffix}"
  appi_name        = "appi-${var.project_name}-${var.environment}-${local.suffix}"
  openai_name      = "oai-${var.project_name}-${var.environment}-${local.suffix}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
}

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 10 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 10 chars."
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
variable "owner" {
  type    = string
  default = "Platform-Team"
}
variable "cost_center" {
  type    = string
  default = "Engineering"
}
variable "log_retention_days" {
  type    = number
  default = 30
}
variable "openai_sku" {
  type    = string
  default = "S0"
}

resource "azurerm_resource_group" "main" {
  name     = local.rg_name
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_application_insights" "main" {
  name                = local.appi_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "other"
  tags                = local.common_tags
}

resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = true
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                       = local.kv_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 7
  tags                       = local.common_tags
}

# Azure OpenAI — used as the base model endpoint for fine-tuning
resource "azurerm_cognitive_account" "openai" {
  name                  = local.openai_name
  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  kind                  = "OpenAI"
  sku_name              = var.openai_sku
  custom_subdomain_name = local.openai_name
  tags                  = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# AI Foundry Hub workspace (AML workspace — Hub kind requires azurerm v4; v3 uses Default)
resource "azurerm_machine_learning_workspace" "hub" {
  name                    = local.hub_name
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  application_insights_id = azurerm_application_insights.main.id
  key_vault_id            = azurerm_key_vault.main.id
  storage_account_id      = azurerm_storage_account.main.id
  container_registry_id   = azurerm_container_registry.main.id
  tags                    = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_monitor_diagnostic_setting" "hub" {
  name                       = "diag-hub"
  target_resource_id         = azurerm_machine_learning_workspace.hub.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AmlComputeClusterEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

output "resource_group_name" { value = azurerm_resource_group.main.name }
output "ai_foundry_hub_id" { value = azurerm_machine_learning_workspace.hub.id }
output "openai_endpoint" { value = azurerm_cognitive_account.openai.endpoint }
output "storage_account_name" { value = azurerm_storage_account.main.name }
