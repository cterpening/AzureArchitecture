resource "azurerm_log_analytics_workspace" "spokes" {
  name                = "log-${var.name}-workloads"
  location            = var.regions[0]
  resource_group_name = azurerm_resource_group.workloads.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_user_assigned_identity" "reader" {
  name                = "id-${var.name}-spoke-observer"
  location            = var.regions[0]
  resource_group_name = azurerm_resource_group.workloads.name
  tags                = local.tags
}
resource "azurerm_role_assignment" "reader" {
  principal_id                     = azurerm_user_assigned_identity.reader.principal_id
  scope                            = azurerm_resource_group.workloads.id
  role_definition_name             = "Monitoring Reader"
  skip_service_principal_aad_check = true
}
resource "azurerm_monitor_diagnostic_setting" "spokes" {
  for_each                   = azurerm_virtual_network.workload
  name                       = "spoke-metrics"
  target_resource_id         = each.value.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.spokes.id
  enabled_metric { category = "AllMetrics" }
}
output "monitoring_identity_id" { value = azurerm_user_assigned_identity.reader.id }
