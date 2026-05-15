data "azurerm_role_definition" "storage_blob_data_contributor" {
  name = "Storage Blob Data Contributor"
}

data "azurerm_role_definition" "acr_pull" {
  name = "AcrPull"
}

data "azurerm_role_definition" "key_vault_secrets_user" {
  name = "Key Vault Secrets User"
}

# AML workspace → Storage
resource "azurerm_role_assignment" "aml_workspace_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_machine_learning_workspace.main.identity[0].principal_id
}

# AML workspace → ACR
resource "azurerm_role_assignment" "aml_workspace_acr" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_machine_learning_workspace.main.identity[0].principal_id
}

# AML workspace → Key Vault
resource "azurerm_role_assignment" "aml_workspace_key_vault" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_machine_learning_workspace.main.identity[0].principal_id
}

# Compute cluster → Storage
resource "azurerm_role_assignment" "compute_cluster_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_machine_learning_compute_cluster.main.identity[0].principal_id
}

# Compute cluster → ACR
resource "azurerm_role_assignment" "compute_cluster_acr" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_machine_learning_compute_cluster.main.identity[0].principal_id
}
