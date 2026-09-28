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
  suffix       = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  rg_name      = "rg-${var.project_name}-${var.environment}-${local.suffix}"
  aml_name     = "aml-${var.project_name}-${var.environment}-${local.suffix}"
  storage_name = "st${var.project_name}${local.suffix}"
  acr_name     = "acr${var.project_name}${local.suffix}"
  kv_name      = "kv-${var.project_name}-${var.environment}-${local.suffix}"
  log_name     = "log-${var.project_name}-${var.environment}-${local.suffix}"
  appi_name    = "appi-${var.project_name}-${var.environment}-${local.suffix}"
  compute_name = "cpu-batch-${var.project_name}"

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
  default = "eastus2"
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
variable "compute_cluster_vm_size" {
  description = "VM SKU for batch inference compute cluster"
  type        = string
  default     = "Standard_DS3_v2"
}
variable "compute_cluster_min_nodes" {
  type    = number
  default = 0
}
variable "compute_cluster_max_nodes" {
  type    = number
  default = 4
}
variable "acr_sku" {
  type    = string
  default = "Basic"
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

resource "azurerm_storage_container" "inputs" {
  name                  = "batch-inputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "outputs" {
  name                  = "batch-outputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "models" {
  name                  = "models"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.acr_sku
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

resource "azurerm_machine_learning_workspace" "main" {
  name                    = local.aml_name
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

# Batch inference compute cluster — scales to zero by default
resource "azurerm_machine_learning_compute_cluster" "batch" {
  name                          = local.compute_name
  machine_learning_workspace_id = azurerm_machine_learning_workspace.main.id
  location                      = azurerm_resource_group.main.location
  vm_priority                   = "Dedicated"
  vm_size                       = var.compute_cluster_vm_size

  scale_settings {
    min_node_count                       = var.compute_cluster_min_nodes
    max_node_count                       = var.compute_cluster_max_nodes
    scale_down_nodes_after_idle_duration = "PT15M"
  }

  identity {
    type = "SystemAssigned"
  }
}

# Grant AML workspace Storage Blob Data Contributor
resource "azurerm_role_assignment" "aml_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_machine_learning_workspace.main.identity[0].principal_id
}

# Grant AML workspace ACR Pull
resource "azurerm_role_assignment" "aml_acr" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_machine_learning_workspace.main.identity[0].principal_id
}

resource "azurerm_monitor_diagnostic_setting" "aml" {
  name                       = "diag-aml"
  target_resource_id         = azurerm_machine_learning_workspace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AmlComputeClusterEvent"
  }
  enabled_log {
    category = "AmlComputeJobEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

output "resource_group_name" { value = azurerm_resource_group.main.name }
output "aml_workspace_id" { value = azurerm_machine_learning_workspace.main.id }
output "batch_compute_cluster_name" { value = azurerm_machine_learning_compute_cluster.batch.name }
output "storage_account_name" { value = azurerm_storage_account.main.name }
output "container_registry_login_server" { value = azurerm_container_registry.main.login_server }
