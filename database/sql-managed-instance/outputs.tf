output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "sqlmi_fqdn" {
  value = azurerm_mssql_managed_instance.main.fqdn
}

output "sqlmi_id" {
  value = azurerm_mssql_managed_instance.main.id
}