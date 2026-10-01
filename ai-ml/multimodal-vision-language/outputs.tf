output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "openai_endpoint" {
  value = azurerm_cognitive_account.openai.endpoint
}

output "vision_endpoint" {
  value = azurerm_cognitive_account.vision.endpoint
}

output "speech_endpoint" {
  value = azurerm_cognitive_account.speech.endpoint
}

output "apim_gateway_url" {
  value = azurerm_api_management.main.gateway_url
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}