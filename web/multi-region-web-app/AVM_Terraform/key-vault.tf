# Regional Key Vaults
resource "azurerm_key_vault" "regional" {
  for_each                   = local.regions
  name                       = substr(replace("${var.resource_prefix}${each.key}kv${random_string.suffix.result}", "-", ""), 0, 24)
  location                   = each.value.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = false
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
  tags                       = merge(var.tags, { RegionRole = each.key })
}

resource "azurerm_key_vault_access_policy" "deployer" {
  for_each     = local.regions
  key_vault_id = azurerm_key_vault.regional[each.key].id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  secret_permissions = ["Get", "List", "Set", "Delete", "Purge"]
}

# Grant Web App access to Key Vault
resource "azurerm_key_vault_access_policy" "web_app" {
  for_each     = local.regions
  key_vault_id = azurerm_key_vault.regional[each.key].id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_linux_web_app.regional[each.key].identity[0].principal_id

  secret_permissions = ["Get", "List"]
}
