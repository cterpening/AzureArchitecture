output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "apim_gateway_url" {
  value = azurerm_api_management.main.gateway_url
}

output "apim_portal_url" {
  value = azurerm_api_management.main.portal_url
}

output "api_center_name" {
  value = jsondecode(azurerm_resource_group_template_deployment.api_center.output_content).apiCenterName.value
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}