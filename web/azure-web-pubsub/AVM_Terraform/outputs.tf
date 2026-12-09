output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "web_pubsub_name" {
  description = "Azure Web PubSub service name."
  value       = module.webpubsub_main.name
}

output "web_pubsub_hostname" {
  description = "Web PubSub service hostname."
  value       = module.webpubsub_main.hostname
}

output "web_pubsub_id" {
  description = "Web PubSub resource ID."
  value       = module.webpubsub_main.resource_id
}

output "primary_connection_string" {
  description = "Primary connection string (sensitive)."
  value       = data.azurerm_web_pubsub.main_export.primary_connection_string
  sensitive   = true
}

output "primary_access_key" {
  description = "Primary access key (sensitive)."
  value       = data.azurerm_web_pubsub.main_export.primary_access_key
  sensitive   = true
}

output "system_identity_principal_id" {
  description = "System-assigned managed identity principal ID."
  value       = module.webpubsub_main.system_assigned_mi_principal_id
}
