# Resource Group
output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

# Batch Account
output "batch_account_name" {
  description = "Name of the Batch account"
  value       = nonsensitive(module.batch_main.resource.name)
}

output "batch_account_id" {
  description = "ID of the Batch account"
  value       = module.batch_main.resource_id
}

output "batch_account_endpoint" {
  description = "Endpoint of the Batch account"
  value       = nonsensitive(module.batch_main.resource.account_endpoint)
}

# Batch Pool
output "batch_pool_name" {
  description = "Name of the Batch pool"
  value       = azurerm_batch_pool.main.name
}

output "batch_pool_id" {
  description = "ID of the Batch pool"
  value       = azurerm_batch_pool.main.id
}

# Storage Account
output "storage_account_name" {
  description = "Name of the storage account"
  value       = azurerm_storage_account.main.name
}

output "storage_account_id" {
  description = "ID of the storage account"
  value       = azurerm_storage_account.main.id
}

output "storage_account_primary_blob_endpoint" {
  description = "Primary blob endpoint of the storage account"
  value       = azurerm_storage_account.main.primary_blob_endpoint
}

output "storage_containers" {
  description = "Names of the storage containers"
  value       = [for c in azurerm_storage_container.containers : c.name]
}

# Key Vault
output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "key_vault_id" {
  description = "ID of the Key Vault"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

# Virtual Network
output "vnet_id" {
  description = "ID of the virtual network"
  value       = var.enable_vnet_integration ? azurerm_virtual_network.main[0].id : null
}

output "vnet_name" {
  description = "Name of the virtual network"
  value       = var.enable_vnet_integration ? azurerm_virtual_network.main[0].name : null
}

output "batch_subnet_id" {
  description = "ID of the batch subnet"
  value       = var.enable_vnet_integration ? azurerm_subnet.batch[0].id : null
}

# Container Registry
output "container_registry_name" {
  description = "Name of the Container Registry"
  value       = var.enable_container_registry ? azapi_resource.registry[0].name : null
}

output "container_registry_id" {
  description = "ID of the Container Registry"
  value       = var.enable_container_registry ? azapi_resource.registry[0].id : null
}

output "container_registry_login_server" {
  description = "Login server of the Container Registry"
  value       = var.enable_container_registry ? azapi_resource.registry[0].output.properties.loginServer : null
}

# Monitoring
output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].name)
}

output "application_insights_id" {
  description = "ID of Application Insights"
  value       = try(azurerm_application_insights.main[0].id, null)
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = one(azurerm_application_insights.main[*].instrumentation_key)
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

# Identity
output "batch_pool_identity_id" {
  description = "ID of the Batch pool user-assigned identity"
  value       = azurerm_user_assigned_identity.batch_pool.id
}

output "batch_pool_identity_principal_id" {
  description = "Principal ID of the Batch pool user-assigned identity"
  value       = azurerm_user_assigned_identity.batch_pool.principal_id
}

output "batch_pool_identity_client_id" {
  description = "Client ID of the Batch pool user-assigned identity"
  value       = azurerm_user_assigned_identity.batch_pool.client_id
}
