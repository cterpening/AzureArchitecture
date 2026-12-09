# ---------------------------------------------------------------------------
# Storage Account — hub artifacts
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "main" {
  name                            = local.storage_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.common_tags

  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }
}

# ---------------------------------------------------------------------------
# Private Endpoint — Storage (blob)
# ---------------------------------------------------------------------------

resource "azurerm_private_endpoint" "storage_blob" {
  name                = "pe-${local.storage_name}-blob"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.common_tags

  private_service_connection {
    name                           = "psc-${local.storage_name}-blob"
    private_connection_resource_id = azurerm_storage_account.main.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name = "dns-${local.storage_name}-blob"
    private_dns_zone_ids = [
      azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"].id
    ]
  }
}

# ---------------------------------------------------------------------------
# Key Vault
# ---------------------------------------------------------------------------

resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  tags                       = local.common_tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
}

# ---------------------------------------------------------------------------
# Private Endpoint — Key Vault
# ---------------------------------------------------------------------------

resource "azurerm_private_endpoint" "key_vault" {
  name                = "pe-${local.key_vault_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.common_tags

  private_service_connection {
    name                           = "psc-${local.key_vault_name}"
    private_connection_resource_id = azurerm_key_vault.main.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name = "dns-${local.key_vault_name}"
    private_dns_zone_ids = [
      azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"].id
    ]
  }
}
