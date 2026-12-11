data "azurerm_subscription" "current" {}

# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_security_center_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  scope        = data.azurerm_subscription.current.id
  workspace_id = azurerm_log_analytics_workspace.main[0].id
}

resource "azurerm_security_center_contact" "main" {
  name                = "default1"
  email               = var.owner
  phone               = "+1-555-000-0001"
  alert_notifications = true
  alerts_to_admins    = true
}
