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
    DataClassification = "PHI"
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
# Azure Health Data Services Workspace
# ---------------------------------------------------------------------------

resource "azurerm_healthcare_workspace" "main" {
  name                = "hdws-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# FHIR Service (R4)
# ---------------------------------------------------------------------------

resource "azurerm_healthcare_fhir_service" "main" {
  name                = "fhir-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  workspace_id        = azurerm_healthcare_workspace.main.id
  kind                = "fhir-R4"
  tags                = local.common_tags

  authentication {
    authority = "https://login.microsoftonline.com/${data.azurerm_client_config.current.tenant_id}"
    audience  = "https://${var.project_name}-fhir.azurehealthcareapis.com"
  }

  identity {
    type = "SystemAssigned"
  }
}

# ---------------------------------------------------------------------------
# DICOM Service (medical imaging)
# ---------------------------------------------------------------------------

resource "azurerm_healthcare_dicom_service" "main" {
  name         = "dicom-${var.project_name}-${local.resource_suffix}"
  workspace_id = azurerm_healthcare_workspace.main.id
  location     = azurerm_resource_group.main.location
  tags         = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# ---------------------------------------------------------------------------
# Storage Account (FHIR bulk export)
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "fhir_export" {
  name                     = "stfhir${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_storage_container" "fhir_export" {
  name                  = "fhir-exports"
  storage_account_name  = azurerm_storage_account.fhir_export.name
  container_access_type = "private"
}

# RBAC — FHIR service → storage (bulk export)
resource "azurerm_role_assignment" "fhir_storage_contributor" {
  scope                = azurerm_storage_account.fhir_export.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_healthcare_fhir_service.main.identity[0].principal_id
}

# ---------------------------------------------------------------------------
# Key Vault (customer-managed keys for at-rest encryption)
# ---------------------------------------------------------------------------

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "premium"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "fhir_diag" {
  name                       = "diag-fhir-${local.resource_suffix}"
  target_resource_id         = azurerm_healthcare_fhir_service.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AuditLogs"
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

variable "log_retention_days" {
  type    = number
  default = 90
}

variable "owner" {
  type    = string
  default = "Clinical-Team"
}

variable "cost_center" {
  type    = string
  default = "Healthcare"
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

output "fhir_service_url" {
  value = "https://${azurerm_healthcare_fhir_service.main.name}.fhir.azurehealthcareapis.com"
}

output "dicom_service_id" {
  value = azurerm_healthcare_dicom_service.main.id
}

output "storage_account_name" {
  value = azurerm_storage_account.fhir_export.name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
