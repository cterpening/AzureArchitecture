output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "sqlmi_fqdn" {
  value = nonsensitive(module.instance_main.resource.fqdn)
}

output "sqlmi_id" {
  value = module.instance_main.resource_id
}
