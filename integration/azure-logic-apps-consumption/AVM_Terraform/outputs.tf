output "logic_app_id" {
  value = module.workflow_main.resource_id
}

output "logic_app_access_endpoint" {
  value = data.azurerm_logic_app_workflow.main_export.access_endpoint
}
