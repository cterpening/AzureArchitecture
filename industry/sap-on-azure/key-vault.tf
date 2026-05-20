resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 90
  tags                       = local.common_tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = []
    virtual_network_subnet_ids = [
      azurerm_subnet.app.id,
      azurerm_subnet.db.id,
      azurerm_subnet.mgmt.id,
    ]
  }
}

# ---------------------------------------------------------------------------
# Key Vault RBAC — deploying principal gets Secrets Officer for bootstrapping
# ---------------------------------------------------------------------------

resource "azurerm_role_assignment" "kv_deployer_secrets_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# ---------------------------------------------------------------------------
# Key Vault RBAC — ASCS VMs (Secrets User for SAP credential retrieval)
# ---------------------------------------------------------------------------

resource "azurerm_role_assignment" "kv_ascs_secrets_user" {
  count = var.enable_ha ? 2 : 1

  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_virtual_machine.ascs[count.index].identity[0].principal_id
}

# ---------------------------------------------------------------------------
# Key Vault RBAC — HANA VMs (Secrets User)
# ---------------------------------------------------------------------------

resource "azurerm_role_assignment" "kv_hana_secrets_user" {
  count = var.enable_ha ? 2 : 1

  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_virtual_machine.hana[count.index].identity[0].principal_id
}
