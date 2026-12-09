output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "route_server_id" {
  value = module.router_main.resource_id
}
