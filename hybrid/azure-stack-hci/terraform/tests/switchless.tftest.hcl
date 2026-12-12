mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000002", client_id = "00000000-0000-0000-0000-000000000003"
      object_id = "00000000-0000-0000-0000-000000000004", subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azapi" {}
mock_provider "random" {}
override_resource {
  target          = azurerm_stack_hci_cluster.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/site/providers/Microsoft.AzureStackHCI/clusters/cluster" }
}
variables {
  project_name    = "site"
  resource_suffix = "fixture"
  switchless = {
    profile  = jsondecode(file("../switchless/tests/profile-3.json"))
    siteData = { domainFqdn = "site.example.invalid", infrastructureNetwork = [{ useDhcp = false, subnetMask = "255.255.255.0", gateway = "10.8.0.1" }] }
  }
}
run "disabled_by_default" {
  command = plan
  variables { switchless = null }
  assert {
    condition     = length(azapi_resource.switchless) == 0
    error_message = "Existing registered foundations have no physical rollout."
  }
}
run "three_nodes_validate" {
  command = plan
  assert {
    condition     = azapi_resource.switchless[0].body.properties.deploymentMode == "Validate" && length(azapi_resource.switchless[0].body.properties.arcNodeResourceIds) == 3 && !azapi_resource.switchless[0].body.properties.deploymentConfiguration.scaleUnits[0].deploymentData.hostNetwork.enableStorageAutoIp && length(azapi_resource.switchless[0].body.properties.deploymentConfiguration.scaleUnits[0].deploymentData.hostNetwork.storageNetworks) == 4 && azapi_resource.switchless[0].body.properties.deploymentConfiguration.scaleUnits[0].deploymentData.domainFqdn == "site.example.invalid"
    error_message = "Submit all three Arc nodes, the explicit per-adapter IPv4 addresses and the original OEM site settings."
  }
}
run "four_nodes_deploy" {
  command = plan
  variables { switchless = merge(var.switchless, { mode = "Deploy", profile = jsondecode(file("../switchless/tests/profile-4.json")) }) }
  assert {
    condition     = azapi_resource.switchless[0].body.properties.deploymentMode == "Deploy" && length(azapi_resource.switchless[0].body.properties.arcNodeResourceIds) == 4 && length(azapi_resource.switchless[0].body.properties.deploymentConfiguration.scaleUnits[0].deploymentData.hostNetwork.storageNetworks) == 6 && length(azapi_resource.switchless[0].body.properties.deploymentConfiguration.scaleUnits[0].deploymentData.physicalNodes) == 4
    error_message = "Four servers require six direct-link storage adapters per server and the explicit Deploy mode."
  }
}
run "reject_partial_profile" {
  command = plan
  variables { switchless = merge(var.switchless, { profile = merge(var.switchless.profile, { arcNodeResourceIds = [] }) }) }
  expect_failures = [var.switchless]
}
