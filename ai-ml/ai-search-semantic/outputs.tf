output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "search_service_name" {
  description = "Azure AI Search service name."
  value       = azurerm_search_service.main.name
}

output "search_service_id" {
  description = "Azure AI Search service resource ID."
  value       = azurerm_search_service.main.id
}

output "search_service_endpoint" {
  description = "Search service HTTPS endpoint."
  value       = "https://${azurerm_search_service.main.name}.search.windows.net"
}

output "search_primary_key" {
  description = "Admin key for the search service (sensitive)."
  value       = azurerm_search_service.main.primary_key
  sensitive   = true
}

output "storage_account_name" {
  description = "Storage account for document source."
  value       = azurerm_storage_account.docs.name
}

output "managed_identity_principal_id" {
  description = "System-assigned managed identity principal ID."
  value       = azurerm_search_service.main.identity[0].principal_id
}
