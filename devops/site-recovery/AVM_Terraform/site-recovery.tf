# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

# Both old addresses named the same Azure group. Forget the duplicate without deleting the group.
removed {
  from = azurerm_resource_group.primary
  lifecycle {
    destroy = false
  }
}

resource "azurerm_resource_group" "secondary" {
  name     = local.resource_group_name
  location = var.location_secondary
  tags     = local.tags

  lifecycle {
    # Resource group metadata location is immutable. Keep the existing group's location on adoption.
    ignore_changes = [location]
  }
}

module "vault_asr" {
  source  = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"

  name                         = "rsv-${local.prefix}-asr"
  location                     = var.location_secondary
  resource_group_name          = azurerm_resource_group.secondary.name
  sku                          = "Standard"
  tags                         = local.tags
  soft_delete_enabled          = "Enabled"
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = false
  immutability                 = null
  enable_telemetry             = var.enable_avm_telemetry
}

resource "azurerm_site_recovery_fabric" "primary" {
  name                = "fabric-primary"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = module.vault_asr.resource.name
  location            = var.location_primary
}

resource "azurerm_site_recovery_fabric" "secondary" {
  name                = "fabric-secondary"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = module.vault_asr.resource.name
  location            = var.location_secondary
}

resource "azurerm_site_recovery_protection_container" "primary" {
  name                 = "pc-primary"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = module.vault_asr.resource.name
  recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
}

resource "azurerm_site_recovery_protection_container" "secondary" {
  name                 = "pc-secondary"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = module.vault_asr.resource.name
  recovery_fabric_name = azurerm_site_recovery_fabric.secondary.name
}

resource "azurerm_site_recovery_replication_policy" "policy" {
  name                                                 = "policy-24h-rpo"
  resource_group_name                                  = azurerm_resource_group.secondary.name
  recovery_vault_name                                  = module.vault_asr.resource.name
  recovery_point_retention_in_minutes                  = 1440 # 24 hours
  application_consistent_snapshot_frequency_in_minutes = 60
}

resource "azurerm_site_recovery_protection_container_mapping" "mapping" {
  name                                      = "mapping-primary-to-secondary"
  resource_group_name                       = azurerm_resource_group.secondary.name
  recovery_vault_name                       = module.vault_asr.resource.name
  recovery_fabric_name                      = azurerm_site_recovery_fabric.primary.name
  recovery_source_protection_container_name = azurerm_site_recovery_protection_container.primary.name
  recovery_target_protection_container_id   = azurerm_site_recovery_protection_container.secondary.id
  recovery_replication_policy_id            = azurerm_site_recovery_replication_policy.policy.id
}

resource "azurerm_virtual_network" "primary" {
  name                = "vnet-${local.prefix}-primary"
  location            = var.location_primary
  resource_group_name = azurerm_resource_group.secondary.name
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

resource "azurerm_site_recovery_network_mapping" "network_mapping" {
  name                        = "netmap-primary-to-secondary"
  resource_group_name         = azurerm_resource_group.secondary.name
  recovery_vault_name         = module.vault_asr.resource.name
  source_recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
  target_recovery_fabric_name = azurerm_site_recovery_fabric.secondary.name
  source_network_id           = azurerm_virtual_network.primary.id
  target_network_id           = azurerm_virtual_network.secondary.id
}
