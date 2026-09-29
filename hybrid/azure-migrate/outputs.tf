output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "migrate_project_deployment_id" {
  description = "Azure Migrate project ARM deployment ID"
  value       = azurerm_resource_group_template_deployment.migrate_project.id
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = azurerm_log_analytics_workspace.this.id
}

output "storage_account_id" {
  description = "Storage account ID"
  value       = azurerm_storage_account.this.id
}
