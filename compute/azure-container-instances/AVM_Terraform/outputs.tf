output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "container_group_id" {
  value = module.group_main.resource_id
}

output "container_group_ip" {
  value = module.group_main.ip_address
}

output "container_group_fqdn" {
  value = module.group_main.fqdn
}
