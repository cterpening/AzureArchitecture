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
  location = var.secondary_location
  tags     = local.tags

  lifecycle {
    # Resource group metadata location is immutable. Keep the existing group's location on adoption.
    ignore_changes = [location]
  }
}

resource "azurerm_recovery_services_vault" "main" {
  name                = "rsv-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  sku                 = "Standard"
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_site_recovery_replication_policy" "main" {
  name                                                 = "asr-policy-vmware-${var.environment}"
  resource_group_name                                  = azurerm_resource_group.secondary.name
  recovery_vault_name                                  = azurerm_recovery_services_vault.main.name
  recovery_point_retention_in_minutes                  = 1440
  application_consistent_snapshot_frequency_in_minutes = 60

  depends_on = [data.azapi_resource.backup_config]
}

resource "azurerm_site_recovery_fabric" "primary" {
  name                = "fabric-primary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name
  location            = local.location

  depends_on = [data.azapi_resource.backup_config]
}

resource "azurerm_site_recovery_fabric" "secondary" {
  name                = "fabric-secondary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name
  location            = var.secondary_location

  depends_on = [data.azapi_resource.backup_config]
}

resource "azurerm_site_recovery_protection_container" "primary" {
  name                 = "pc-primary-${var.environment}"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = azurerm_recovery_services_vault.main.name
  recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
}

resource "azurerm_site_recovery_protection_container" "secondary" {
  name                 = "pc-secondary-${var.environment}"
  resource_group_name  = azurerm_resource_group.secondary.name
  recovery_vault_name  = azurerm_recovery_services_vault.main.name
  recovery_fabric_name = azurerm_site_recovery_fabric.secondary.name
}

resource "azurerm_site_recovery_protection_container_mapping" "main" {
  name                                      = "pcm-${var.environment}"
  resource_group_name                       = azurerm_resource_group.secondary.name
  recovery_vault_name                       = azurerm_recovery_services_vault.main.name
  recovery_fabric_name                      = azurerm_site_recovery_fabric.primary.name
  recovery_source_protection_container_name = azurerm_site_recovery_protection_container.primary.name
  recovery_target_protection_container_id   = azurerm_site_recovery_protection_container.secondary.id
  recovery_replication_policy_id            = azurerm_site_recovery_replication_policy.main.id
}