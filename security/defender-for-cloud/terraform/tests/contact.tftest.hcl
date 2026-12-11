mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { subscription_id = "00000000-0000-0000-0000-000000000001" }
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
      azurerm_security_center_contact.contact.name == "default1" &&
      azurerm_security_center_contact.contact.email == "platform-team@example.com" &&
      (azurerm_security_center_contact.contact.phone == null || azurerm_security_center_contact.contact.phone == "") &&
      azurerm_security_center_contact.contact.alert_notifications &&
      azurerm_security_center_contact.contact.alerts_to_admins
    )
    error_message = "The original subscription contact must retain its name and notification recipients."
  }

  assert {
    condition = (
      one(azurerm_security_center_workspace.sc_workspace).scope == "/subscriptions/00000000-0000-0000-0000-000000000001" &&
      one(azurerm_security_center_workspace.sc_workspace).workspace_id == one(azurerm_log_analytics_workspace.law).id &&
      one(azurerm_log_analytics_workspace.law).retention_in_days == 90
    )
    error_message = "Monitoring must keep the 90-day workspace assignment at subscription scope."
  }

  assert {
    condition = tomap({
      for plan in [
        azurerm_security_center_subscription_pricing.defender_vms,
        azurerm_security_center_subscription_pricing.defender_sql,
        azurerm_security_center_subscription_pricing.defender_storage,
        azurerm_security_center_subscription_pricing.defender_containers,
        azurerm_security_center_subscription_pricing.defender_keyvault,
        azurerm_security_center_subscription_pricing.defender_arm
      ] : plan.resource_type => plan.tier
      }) == tomap({
      VirtualMachines = "Standard", SqlServers = "Standard", StorageAccounts = "Standard",
      Containers      = "Standard", KeyVaults = "Standard", Arm = "Standard"
    })
    error_message = "Retain all six Standard subscription pricing plans."
  }

  assert {
    condition = alltrue([
      for assignment in [azurerm_subscription_policy_assignment.asb, azurerm_subscription_policy_assignment.require_tags] :
      assignment.subscription_id == "/subscriptions/00000000-0000-0000-0000-000000000001" && one(assignment.identity).type == "SystemAssigned"
    ])
    error_message = "Keep both managed-identity policy assignments at subscription scope."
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
      azurerm_security_center_contact.contact.name == "default1" &&
      azurerm_security_center_contact.contact.email == var.owner &&
      azurerm_security_center_contact.contact.alert_notifications &&
      azurerm_security_center_contact.contact.alerts_to_admins &&
      length(azurerm_log_analytics_workspace.law) == 0 &&
      length(azurerm_security_center_workspace.sc_workspace) == 0
    )
    error_message = "Disabling monitoring must keep the contact and send alerts to the selected owner and subscription administrators."
  }
}
