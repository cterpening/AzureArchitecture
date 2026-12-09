output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "function_app_name" {
  value = module.function_main.name
}

output "function_app_hostname" {
  value = nonsensitive(module.function_main.resource.output.properties.defaultHostName)
}
