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

variable "secondary_location" {
  type    = string
  default = "westus2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "asr-avs"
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

# Primary region resource group (source AVS location)
resource "azurerm_resource_group" "primary" {
  name     = "rg-${var.workload}-primary-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Secondary region resource group (DR target)
resource "azurerm_resource_group" "secondary" {
  name     = "rg-${var.workload}-secondary-${var.environment}"
  location = var.secondary_location
  tags     = local.tags
}

# Recovery Services Vault in secondary region for ASR
resource "azurerm_recovery_services_vault" "this" {
  name                = "rsv-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  sku                 = "Standard"
  soft_delete_enabled = true
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

# Site Recovery Replication Policy for VMware replication
resource "azurerm_site_recovery_replication_policy" "this" {
  name                                                 = "asr-policy-vmware-${var.environment}"
  resource_group_name                                  = azurerm_resource_group.secondary.name
  recovery_vault_name                                  = azurerm_recovery_services_vault.this.name
  recovery_point_retention_in_minutes                  = 1440
  application_consistent_snapshot_frequency_in_minutes = 60
}

# Site Recovery Fabric (primary location)
resource "azurerm_site_recovery_fabric" "primary" {
  name                = "fabric-primary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = azurerm_recovery_services_vault.this.name
  location            = var.location
}

# Site Recovery Fabric (secondary / recovery location)
resource "azurerm_site_recovery_fabric" "secondary" {
  name                = "fabric-secondary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = azurerm_recovery_services_vault.this.name
  location            = var.secondary_location
}

# Protection Container (primary)
resource "azurerm_site_recovery_protection_container" "primary" {
  name                 = "pc-primary-${var.environment}"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = azurerm_recovery_services_vault.this.name
  recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
}

# Protection Container (secondary)
resource "azurerm_site_recovery_protection_container" "secondary" {
  name                 = "pc-secondary-${var.environment}"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = azurerm_recovery_services_vault.this.name
  recovery_fabric_name = azurerm_site_recovery_fabric.secondary.name
}

# Container Mapping
resource "azurerm_site_recovery_protection_container_mapping" "this" {
  name                                      = "pcm-${var.environment}"
  resource_group_name                       = azurerm_resource_group.secondary.name
  recovery_vault_name                       = azurerm_recovery_services_vault.this.name
  recovery_fabric_name                      = azurerm_site_recovery_fabric.primary.name
  recovery_source_protection_container_name = azurerm_site_recovery_protection_container.primary.name
  recovery_target_protection_container_id   = azurerm_site_recovery_protection_container.secondary.id
  recovery_replication_policy_id            = azurerm_site_recovery_replication_policy.this.id
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-site-recovery-avs"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-site-recovery-avs"
  target_resource_id         = azurerm_recovery_services_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

