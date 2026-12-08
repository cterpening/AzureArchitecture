# ---------------------------------------------------------------------------
# RBAC — Managed Identity permissions
# ---------------------------------------------------------------------------

# Key Vault Certificates Officer — allows managed identity to manage certificates
resource "azurerm_role_assignment" "identity_kv_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Certificates Officer"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

# Key Vault Crypto User — allows managed identity to use keys
resource "azurerm_role_assignment" "identity_kv_crypto" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Crypto User"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

# Key Vault Reader — allows Azure Firewall to read the TLS CA certificate
resource "azurerm_role_assignment" "firewall_kv_reader" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Reader"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

# Log Analytics Contributor — for workspace operations
moved {
  from = azurerm_role_assignment.identity_log_analytics
  to   = azurerm_role_assignment.identity_log_analytics[0]
}

resource "azurerm_role_assignment" "identity_log_analytics" {
  count = var.enable_monitoring ? 1 : 0

  scope                = try(azurerm_log_analytics_workspace.main[0].id, null)
  role_definition_name = "Log Analytics Contributor"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}
