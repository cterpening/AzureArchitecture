output "resource_group_name" {
  description = "Name of the resource group hosting Arc management resources"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "Resource ID of the management resource group"
  value       = azurerm_resource_group.main.id
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "log_analytics_workspace_key" {
  description = "Primary shared key for the Log Analytics workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].primary_shared_key)
  sensitive   = true
}

output "key_vault_id" {
  description = "Resource ID of the Key Vault"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "arc_onboarding_identity_id" {
  description = "Resource ID of the managed identity used for Arc server onboarding"
  value       = azurerm_user_assigned_identity.arc_onboarding.id
}

output "arc_onboarding_identity_client_id" {
  description = "Client ID of the managed identity used for Arc server onboarding"
  value       = azurerm_user_assigned_identity.arc_onboarding.client_id
}

output "arc_server_ids" {
  description = "Map of Arc-enabled server names to their Azure resource IDs"
  value       = { for k, v in data.azurerm_arc_machine.servers : k => v.id }
}

output "arc_kubernetes_cluster_ids" {
  description = "Map of Arc-enabled Kubernetes cluster names to their Azure resource IDs"
  value       = { for k, v in azurerm_arc_kubernetes_cluster.clusters : k => v.id }
}

output "automation_account_id" {
  description = "Resource ID of the Automation Account (null when update management is disabled)"
  value       = var.enable_update_management ? azurerm_automation_account.main[0].id : null
}

output "linux_onboarding_command" {
  description = "Shell command template to run on each Linux machine to onboard it to Azure Arc"
  value       = local.arc_linux_onboard_cmd
  sensitive   = false
}
