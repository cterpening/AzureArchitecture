output "logic_app_id" {
  value = azurerm_logic_app_workflow.main.id
}

output "logic_app_access_endpoint" {
  value = azurerm_logic_app_workflow.main.access_endpoint
}