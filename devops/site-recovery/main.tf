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
variable "location_primary" {
  description = "Primary Azure region"
  type        = string
  default     = "eastus2"
}

variable "location_secondary" {
  description = "Secondary (recovery) Azure region"
  type        = string
  default     = "westus2"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "workload" {
  description = "Workload name"
  type        = string
  default     = "site-recovery"
}

variable "owner" {
  description = "Owner email"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-DR-001"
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
  prefix = "asr-${var.environment}"
}

# ---------------------------------------------------------------------------
# Resource Groups
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "primary" {
  name     = "rg-${local.prefix}-primary"
  location = var.location_primary
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = "rg-${local.prefix}-secondary"
  location = var.location_secondary
  tags     = local.tags
}

# ---------------------------------------------------------------------------
# Recovery Services Vault (secondary region hosts ASR config)
# ---------------------------------------------------------------------------
resource "azurerm_recovery_services_vault" "asr" {
  name                = "rsv-${local.prefix}-asr"
  location            = var.location_secondary
  resource_group_name = azurerm_resource_group.secondary.name
  sku                 = "Standard"
  soft_delete_enabled = true
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Site Recovery Fabric (primary region)
# ---------------------------------------------------------------------------
resource "azurerm_site_recovery_fabric" "primary" {
  name                = "fabric-primary"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = azurerm_recovery_services_vault.asr.name
  location            = var.location_primary
}

# ---------------------------------------------------------------------------
# Site Recovery Fabric (secondary region)
# ---------------------------------------------------------------------------
resource "azurerm_site_recovery_fabric" "secondary" {
  name                = "fabric-secondary"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = azurerm_recovery_services_vault.asr.name
  location            = var.location_secondary
}

# ---------------------------------------------------------------------------
# Protection Containers
# ---------------------------------------------------------------------------
resource "azurerm_site_recovery_protection_container" "primary" {
  name                 = "pc-primary"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = azurerm_recovery_services_vault.asr.name
  recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
}

resource "azurerm_site_recovery_protection_container" "secondary" {
  name                 = "pc-secondary"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = azurerm_recovery_services_vault.asr.name
  recovery_fabric_name = azurerm_site_recovery_fabric.secondary.name
}

# ---------------------------------------------------------------------------
# Replication Policy
# ---------------------------------------------------------------------------
resource "azurerm_site_recovery_replication_policy" "policy" {
  name                                                 = "policy-24h-rpo"
  resource_group_name                                  = azurerm_resource_group.secondary.name
  recovery_vault_name                                  = azurerm_recovery_services_vault.asr.name
  recovery_point_retention_in_minutes                  = 1440 # 24 hours
  application_consistent_snapshot_frequency_in_minutes = 60
}

# ---------------------------------------------------------------------------
# Protection Container Mapping
# ---------------------------------------------------------------------------
resource "azurerm_site_recovery_protection_container_mapping" "mapping" {
  name                                      = "mapping-primary-to-secondary"
  resource_group_name                       = azurerm_resource_group.secondary.name
  recovery_vault_name                       = azurerm_recovery_services_vault.asr.name
  recovery_fabric_name                      = azurerm_site_recovery_fabric.primary.name
  recovery_source_protection_container_name = azurerm_site_recovery_protection_container.primary.name
  recovery_target_protection_container_id   = azurerm_site_recovery_protection_container.secondary.id
  recovery_replication_policy_id            = azurerm_site_recovery_replication_policy.policy.id
}

# ---------------------------------------------------------------------------
# Virtual Networks (primary + secondary for replicated VMs)
# ---------------------------------------------------------------------------
resource "azurerm_virtual_network" "primary" {
  name                = "vnet-${local.prefix}-primary"
  location            = var.location_primary
  resource_group_name = azurerm_resource_group.primary.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_virtual_network" "secondary" {
  name                = "vnet-${local.prefix}-secondary"
  location            = var.location_secondary
  resource_group_name = azurerm_resource_group.secondary.name
  address_space       = ["10.1.0.0/16"]
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Network Mapping (ASR)
# ---------------------------------------------------------------------------
resource "azurerm_site_recovery_network_mapping" "network_mapping" {
  name                        = "netmap-primary-to-secondary"
  resource_group_name         = azurerm_resource_group.secondary.name
  recovery_vault_name         = azurerm_recovery_services_vault.asr.name
  source_recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
  target_recovery_fabric_name = azurerm_site_recovery_fabric.secondary.name
  source_network_id           = azurerm_virtual_network.primary.id
  target_network_id           = azurerm_virtual_network.secondary.id
}

# ---------------------------------------------------------------------------
# Log Analytics Workspace for diagnostics
# ---------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "law" {
  name                = "law-${local.prefix}-dr"
  location            = var.location_secondary
  resource_group_name = azurerm_resource_group.secondary.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "primary_resource_group" {
  value = azurerm_resource_group.primary.name
}

output "secondary_resource_group" {
  value = azurerm_resource_group.secondary.name
}

output "recovery_vault_id" {
  value = azurerm_recovery_services_vault.asr.id
}

output "replication_policy_id" {
  value = azurerm_site_recovery_replication_policy.policy.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-site-recovery"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-site-recovery"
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

