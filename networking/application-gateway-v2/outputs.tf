output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_gateway_id" {
  value = azurerm_application_gateway.main.id
}

output "gateway_public_ip" {
  value = azurerm_public_ip.appgw.ip_address
}