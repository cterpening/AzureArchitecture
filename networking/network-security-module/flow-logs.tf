resource "azurerm_network_watcher_flow_log" "existing" {
  for_each             = var.legacy_nsg_flow_logs == null ? toset([]) : toset(["web", "data"])
  name                 = "flowlogs-${azurerm_network_security_group.tier[each.key].name}"
  location             = var.location
  resource_group_name  = var.legacy_nsg_flow_logs.network_watcher_resource_group_name
  network_watcher_name = var.legacy_nsg_flow_logs.network_watcher_name
  target_resource_id   = azurerm_network_security_group.tier[each.key].id
  storage_account_id   = var.legacy_nsg_flow_logs.storage_account_id
  enabled              = true
  tags                 = local.tags

  retention_policy {
    enabled = true
    days    = var.legacy_nsg_flow_logs.retention_days
  }

  traffic_analytics {
    enabled               = true
    interval_in_minutes   = 10
    workspace_id          = var.legacy_nsg_flow_logs.workspace_guid
    workspace_region      = var.legacy_nsg_flow_logs.workspace_region
    workspace_resource_id = var.log_analytics_workspace_id
  }
  lifecycle {
    precondition {
      condition     = var.log_analytics_workspace_id != null
      error_message = "Traffic analytics needs the workspace resource ID as well as its GUID and region."
    }
  }
}
