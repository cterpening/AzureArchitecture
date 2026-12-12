output "recovery_site" {
  description = "Direct-mode site coordinates consumed by the managed instance disaster recovery workflow."
  value = {
    subscription   = data.azurerm_client_config.current.subscription_id
    resourceGroup  = local.resource_group_name
    customLocation = var.custom_location_id
    controller     = local.controller_name
  }
  depends_on = [azurerm_resource_group_template_deployment.arc_data_controller]
}
