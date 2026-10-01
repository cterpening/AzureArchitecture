output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "aml_workspace_name" {
  description = "Name of the Azure Machine Learning workspace"
  value       = azurerm_machine_learning_workspace.main.name
}

output "aml_workspace_id" {
  description = "Resource ID of the Azure Machine Learning workspace"
  value       = azurerm_machine_learning_workspace.main.id
}

output "aml_studio_url" {
  description = "URL to the Azure Machine Learning Studio"
  value       = "https://ml.azure.com/workspaces/${azurerm_machine_learning_workspace.main.name}/overview?wsid=${azurerm_machine_learning_workspace.main.id}"
}

output "storage_account_name" {
  description = "Name of the ADLS Gen2 storage account"
  value       = azurerm_storage_account.main.name
}

output "container_registry_name" {
  description = "Name of the Azure Container Registry"
  value       = azurerm_container_registry.main.name
}

output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "app_insights_connection_string" {
  description = "Application Insights connection string"
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "compute_cluster_name" {
  description = "Name of the AML compute cluster"
  value       = azurerm_machine_learning_compute_cluster.main.name
}
