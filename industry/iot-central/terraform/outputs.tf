output "resource_group_name" { value = azurerm_resource_group.main.name }
output "application_name" { value = azurerm_iotcentral_application.main.name }
output "application_url" { value = "https://${var.subdomain}.azureiotcentral.com" }
output "system_identity_principal_id" { value = azurerm_iotcentral_application.main.identity[0].principal_id }
