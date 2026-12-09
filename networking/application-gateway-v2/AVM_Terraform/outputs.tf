output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_gateway_id" {
  value = module.gateway_main.resource_id
}

output "gateway_public_ip" {
  value = azurerm_public_ip.appgw.ip_address
}
