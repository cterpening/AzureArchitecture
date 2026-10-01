output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "web_container_group_name" {
  value = azurerm_container_group.web.name
}

output "acr_login_server" {
  value = azurerm_container_registry.main.login_server
}

output "aci_subnet_id" {
  value = azurerm_subnet.aci.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}