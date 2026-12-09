output "resource_group_name" { value = azurerm_resource_group.main.name }
output "aks_cluster_id" { value = module.cluster_main.resource_id }
output "aks_cluster_name" { value = module.cluster_main.name }
output "aks_oidc_issuer_url" { value = module.cluster_main.oidc_issuer_profile_issuer_url }
output "acr_login_server" { value = azurerm_container_registry.main.login_server }
output "key_vault_uri" { value = azurerm_key_vault.main.vault_uri }
output "log_analytics_workspace_id" { value = try(azurerm_log_analytics_workspace.main[0].id, null) }
output "firewall_private_ip" { value = azurerm_firewall.main.ip_configuration[0].private_ip_address }
