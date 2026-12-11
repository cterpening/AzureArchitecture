mock_provider "azurerm" {
  mock_data "azurerm_subscription" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-defender/providers/Microsoft.OperationalInsights/workspaces/log-defender" }
  }
}

run "subscription_contact_with_monitoring" {
  command = plan

  assert {
    condition = (
      azurerm_security_center_contact.main.name == "default1" &&
      azurerm_security_center_contact.main.email == "platform-team@example.com" &&
      azurerm_security_center_contact.main.phone == "+1-555-000-0001" &&
      azurerm_security_center_contact.main.alert_notifications &&
      azurerm_security_center_contact.main.alerts_to_admins
    )
    error_message = "The original subscription contact must retain its name and notification recipients."
  }

  assert {
    condition = (
      length(azurerm_user_assigned_identity.main) == 1 &&
      one(azurerm_security_center_workspace.main).scope == "/subscriptions/00000000-0000-0000-0000-000000000001" &&
      one(azurerm_security_center_workspace.main).workspace_id == one(azurerm_log_analytics_workspace.main).id &&
      one(azurerm_log_analytics_workspace.main).retention_in_days == 90
    )
    error_message = "Monitoring must keep the 90-day workspace assignment at subscription scope."
  }
}

run "alternate_recipient_without_monitoring" {
  command = plan
  variables {
    owner             = "security-team@example.org"
    enable_monitoring = false
  }

  assert {
    condition = (
      azurerm_security_center_contact.main.name == "default1" &&
      azurerm_security_center_contact.main.email == var.owner &&
      azurerm_security_center_contact.main.alert_notifications &&
      azurerm_security_center_contact.main.alerts_to_admins &&
      length(azurerm_user_assigned_identity.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_security_center_workspace.main) == 0
    )
    error_message = "Disabling monitoring must keep the contact and send alerts to the selected owner and subscription administrators."
  }
}
