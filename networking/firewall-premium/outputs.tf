output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "firewall_private_ip" {
  value = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

output "firewall_public_ip" {
  value = azurerm_public_ip.fw.ip_address
}

output "firewall_id" {
  value = azurerm_firewall.main.id
}
