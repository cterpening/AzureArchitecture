output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "firewall_private_ip" {
  value = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

output "workload_identity_client_id" {
  value = one(azurerm_user_assigned_identity.workload[*].client_id)
}
