output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "acr_name" {
  value = module.registry_main.name
}

output "acr_login_server" {
  value = module.registry_main.login_server
}

output "acr_id" {
  value = module.registry_main.resource_id
}
