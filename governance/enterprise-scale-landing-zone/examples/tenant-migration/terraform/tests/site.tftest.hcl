mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      subscription_id = "11111111-1111-1111-1111-111111111111"
      tenant_id       = "22222222-2222-2222-2222-222222222222"
    }
  }
  mock_data "azurerm_resource_group" {
    defaults = { name = "rg-pilot", location = "eastus" }
  }
}

variables {
  subscription    = "11111111-1111-1111-1111-111111111111"
  expected_tenant = "22222222-2222-2222-2222-222222222222"
  resource_group  = "rg-pilot"
  workspace_id    = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/mon"
  owner_group_id  = "33333333-3333-3333-3333-333333333333"
  operator_cidr   = "192.0.2.10/32"
  site_name       = "pilotsource"
  owner           = "test-team"
  cost_center     = "test-only"
}

run "workload" {
  command = plan
  assert {
    condition = (
      azurerm_linux_web_app.pilot[0].https_only &&
      azurerm_linux_web_app.pilot[0].identity[0].type == "SystemAssigned" &&
      azurerm_linux_web_app.pilot[0].site_config[0].ip_restriction_default_action == "Deny" &&
      !azurerm_linux_web_app.pilot[0].webdeploy_publish_basic_authentication_enabled &&
      !azurerm_storage_account.pilot.shared_access_key_enabled &&
      !azurerm_storage_account.pilot.allow_nested_items_to_be_public &&
      endswith(azurerm_role_assignment.workload[0].role_definition_id, "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1") &&
      azurerm_role_assignment.team.principal_id == var.owner_group_id &&
      length(azurerm_monitor_diagnostic_setting.app) == 1
    )
    error_message = "The private pilot data requires its mapped reader, mapped team and scoped HTTPS app."
  }
}
run "transferable_sidecar" {
  command = plan
  variables { host_workload = false }
  assert {
    condition = (
      length(azurerm_linux_web_app.pilot) == 0 && length(azurerm_role_assignment.workload) == 0 &&
      output.pilot.appPrincipal == "" && output.pilot.endpoint == "" &&
      azurerm_storage_container.pilot.container_access_type == "private"
    )
    error_message = "Only container data and scoped owner access travel in the sidecar."
  }
}
run "wrong_directory" {
  command = plan
  variables { expected_tenant = "44444444-4444-4444-4444-444444444444" }
  expect_failures = [azurerm_storage_account.pilot]
}
