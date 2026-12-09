output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "purview_account_id" {
  value = module.purview_main.resource_id
}

output "purview_principal_id" {
  value = data.azapi_resource.purview_main.output.identity.principalId
}
