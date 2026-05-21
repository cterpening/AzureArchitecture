# RBAC: Give APIM managed identity access to Key Vault secrets
resource "azurerm_role_assignment" "apim_key_vault_secrets" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = azurerm_user_assigned_identity.apim.principal_id
}
