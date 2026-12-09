output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "identity_client_id" {
  value = module.identity_main.client_id
}

output "identity_principal_id" {
  value = module.identity_main.principal_id
}

output "federated_credential_id" {
  value = azurerm_federated_identity_credential.aks.id
}
