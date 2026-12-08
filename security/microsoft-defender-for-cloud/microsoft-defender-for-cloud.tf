# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_security_center_workspace" "main" {
  scope        = "/subscriptions/00000000-0000-0000-0000-000000000000"
  workspace_id = one(azurerm_log_analytics_workspace.main[*].id)
}

resource "azurerm_security_center_contact" "main" {
  email               = var.owner
  phone               = "+1-555-000-0001"
  alert_notifications = true
  alerts_to_admins    = true
}