output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "web_pubsub_name" {
  description = "Azure Web PubSub service name."
  value       = azurerm_web_pubsub.main.name
}

output "web_pubsub_hostname" {
  description = "Web PubSub service hostname."
  value       = azurerm_web_pubsub.main.hostname
}

output "web_pubsub_id" {
  description = "Web PubSub resource ID."
  value       = azurerm_web_pubsub.main.id
}

output "primary_connection_string" {
  description = "Primary connection string (sensitive)."
  value       = azurerm_web_pubsub.main.primary_connection_string
  sensitive   = true
}

output "primary_access_key" {
  description = "Primary access key (sensitive)."
  value       = azurerm_web_pubsub.main.primary_access_key
  sensitive   = true
}

output "system_identity_principal_id" {
  description = "System-assigned managed identity principal ID."
  value       = azurerm_web_pubsub.main.identity[0].principal_id
}
