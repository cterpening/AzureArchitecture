# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-mgmt-groups"
  resource_group_name = azurerm_resource_group.monitoring.name
  location            = azurerm_resource_group.monitoring.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-mgmt-groups-${var.environment}"
  resource_group_name = azurerm_resource_group.monitoring.name
  location            = azurerm_resource_group.monitoring.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.tags
}

resource "azapi_resource" "activity_logs" {
  for_each = var.enable_monitoring ? {
    platform       = azurerm_management_group.platform.id
    workloads      = azurerm_management_group.workloads.id
    sandbox        = azurerm_management_group.sandbox.id
    decommissioned = azurerm_management_group.decommissioned.id
  } : {}

  type      = "Microsoft.Insights/diagnosticSettings@2020-01-01-preview"
  name      = "management-group-activity"
  parent_id = each.value
  body = jsonencode({
    properties = {
      workspaceId = azurerm_log_analytics_workspace.main[0].id
      logs = [
        { category = "Administrative", enabled = true },
        { category = "Policy", enabled = true }
      ]
    }
  })
}
