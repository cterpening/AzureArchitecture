output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "vpn_gateway_id" {
  value = module.gateway_main.virtual_network_gateway.id
}

output "gateway_public_ip" {
  value = azurerm_public_ip.vpngw.ip_address
}
