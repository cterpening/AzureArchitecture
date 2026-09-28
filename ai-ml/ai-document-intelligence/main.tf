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
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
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
  suffix        = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  rg_name       = "rg-${var.project_name}-${var.environment}-${local.suffix}"
  docintel_name = "docintel-${var.project_name}-${var.environment}-${local.suffix}"
  storage_name  = "st${var.project_name}${var.environment}${local.suffix}"
  kv_name       = "kv-${var.project_name}-${var.environment}-${local.suffix}"
  log_name      = "log-${var.project_name}-${var.environment}-${local.suffix}"
  identity_name = "id-${var.project_name}-${var.environment}-${local.suffix}"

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
variable "docintel_sku" {
  type    = string
  default = "S0"
  validation {
    condition     = contains(["F0", "S0"], var.docintel_sku)
    error_message = "Must be F0 (free, dev only) or S0 (standard)."
  }
}

resource "azurerm_resource_group" "main" {
  name     = local.rg_name
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = local.identity_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_storage_container" "documents" {
  name                  = "documents"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "results" {
  name                  = "results"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

# Azure AI Document Intelligence (formerly Form Recognizer)
resource "azurerm_cognitive_account" "docintel" {
  name                  = local.docintel_name
  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  kind                  = "FormRecognizer"
  sku_name              = var.docintel_sku
  custom_subdomain_name = local.docintel_name
  tags                  = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }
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

# Grant managed identity Storage Blob Data Contributor for reading documents
resource "azurerm_role_assignment" "identity_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

# Grant managed identity Cognitive Services User on the doc intelligence resource
resource "azurerm_role_assignment" "identity_docintel" {
  scope                = azurerm_cognitive_account.docintel.id
  role_definition_name = "Cognitive Services User"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_monitor_diagnostic_setting" "docintel" {
  name                       = "diag-docintel"
  target_resource_id         = azurerm_cognitive_account.docintel.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "Audit"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

output "resource_group_name" { value = azurerm_resource_group.main.name }
output "document_intelligence_id" { value = azurerm_cognitive_account.docintel.id }
output "document_intelligence_endpoint" { value = azurerm_cognitive_account.docintel.endpoint }
output "storage_account_name" { value = azurerm_storage_account.main.name }
output "managed_identity_client_id" { value = azurerm_user_assigned_identity.main.client_id }
