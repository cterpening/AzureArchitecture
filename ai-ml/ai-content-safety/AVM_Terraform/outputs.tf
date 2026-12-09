output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "content_safety_endpoint" {
  value = module.cognitive_content_safety.endpoint
}

output "openai_endpoint" {
  value = module.cognitive_openai.endpoint
}
