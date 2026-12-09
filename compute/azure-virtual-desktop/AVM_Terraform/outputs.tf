output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "workspace_url" {
  description = "AVD web client URL"
  value       = "https://client.wvd.microsoft.com/arm/webclient/index.html"
}

output "host_pool_id" {
  description = "AVD Host Pool ID"
  value       = module.hostpool_main.resource_id
}

output "app_group_id" {
  description = "AVD Application Group ID"
  value       = azurerm_virtual_desktop_application_group.main.id
}

output "workspace_id" {
  description = "AVD Workspace ID"
  value       = azurerm_virtual_desktop_workspace.main.id
}

output "storage_account_name" {
  description = "FSLogix profiles storage account"
  value       = azurerm_storage_account.main.name
}

output "registration_token" {
  description = "Session host registration token"
  value       = module.hostpool_main.registrationinfo_token
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = one(azurerm_log_analytics_workspace.main[*].id)
}
