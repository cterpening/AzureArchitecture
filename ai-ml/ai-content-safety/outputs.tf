output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "content_safety_endpoint" {
  value = azurerm_cognitive_account.content_safety.endpoint
}

output "openai_endpoint" {
  value = azurerm_cognitive_account.openai.endpoint
}