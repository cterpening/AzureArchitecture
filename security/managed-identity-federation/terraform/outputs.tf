output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "identity_client_id" {
  value = azurerm_user_assigned_identity.main.client_id
}

output "identity_principal_id" {
  value = azurerm_user_assigned_identity.main.principal_id
}

output "federated_credential_id" {
  value = azurerm_federated_identity_credential.aks.id
}
