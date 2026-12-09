output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "aks_cluster_name" {
  value = module.cluster_aks.name
}

output "oidc_issuer_url" {
  value = module.cluster_aks.oidc_issuer_profile_issuer_url
}

output "workload_identity_client_id" {
  value = azurerm_user_assigned_identity.workload.client_id
}

output "key_vault_uri" {
  value = azurerm_key_vault.kv.vault_uri
}
