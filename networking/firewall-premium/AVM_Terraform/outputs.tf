output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "firewall_private_ip" {
  value = module.firewall_main.resource.ip_configuration[0].private_ip_address
}

output "firewall_public_ip" {
  value = azurerm_public_ip.fw.ip_address
}

output "firewall_id" {
  value = module.firewall_main.resource_id
}
