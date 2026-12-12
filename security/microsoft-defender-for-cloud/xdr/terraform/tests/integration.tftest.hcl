mock_provider "azurerm" {
  mock_data "azurerm_client_config" { defaults = { tenant_id = "00000000-0000-0000-0000-000000000001" } }
}
mock_provider "azapi" {}
variables {
  workspace_id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/soc/providers/Microsoft.OperationalInsights/workspaces/pilot"
  analyst_group_id = "00000000-0000-0000-0000-000000000004"
}
run "defender_portal" {
  command = plan
  assert {
    condition     = length(azapi_resource.xdr) == 0 && length(azapi_resource.cloud) == 0 && azurerm_role_assignment.analyst.scope == var.workspace_id && azurerm_role_assignment.analyst.role_definition_name == "Log Analytics Reader" && strcontains(azapi_resource.membership.body.properties.query, "let incidentId = CaseNumber;")
    error_message = "Retain the portal-managed connector and deploy the scoped membership query."
  }
}
run "azure_portal_connectors" {
  command = plan
  variables {
    portal                = "azure-portal"
    install_xdr           = true
    cloud_subscription_id = "00000000-0000-0000-0000-000000000002"
  }
  assert {
    condition     = azapi_resource.xdr[0].body.properties.dataTypes.incidents.state == "Enabled" && azapi_resource.cloud[0].body.properties.subscriptionId == var.cloud_subscription_id && azapi_resource.cloud[0].body.properties.dataTypes.alerts.state == "Enabled"
    error_message = "Enable XDR incidents and the nominated subscription's cloud alerts."
  }
}
run "duplicate_xdr_rejected" {
  command = plan
  variables { install_xdr = true }
  expect_failures = [var.install_xdr]
}
