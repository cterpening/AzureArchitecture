output "resource_group_name" { value = azurerm_resource_group.main.name }
output "aks_cluster_id" { value = azurerm_kubernetes_cluster.main.id }
output "aks_cluster_name" { value = azurerm_kubernetes_cluster.main.name }
output "aks_oidc_issuer_url" { value = azurerm_kubernetes_cluster.main.oidc_issuer_url }
output "acr_login_server" { value = azurerm_container_registry.main.login_server }
output "key_vault_uri" { value = azurerm_key_vault.main.vault_uri }
output "log_analytics_workspace_id" { value = try(azurerm_log_analytics_workspace.main[0].id, null) }
output "firewall_private_ip" { value = azurerm_firewall.main.ip_configuration[0].private_ip_address }
