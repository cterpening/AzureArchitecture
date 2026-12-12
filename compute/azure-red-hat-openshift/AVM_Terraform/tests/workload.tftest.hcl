mock_provider "azapi" {
  mock_resource "azapi_resource" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.RedHatOpenShift/openShiftClusters/aro-test" }
  }
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test", location = "eastus2" }
  }

  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {}

variables {
  service_principal_client_id     = "00000000-0000-0000-0000-000000000004"
  service_principal_client_secret = "synthetic-fixture-only"
  openshift_version               = "4.15.36"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.openshift_main.resource_id != ""
    error_message = "The openshift_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.openshift_main.resource_id != ""
    error_message = "The openshift_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

override_resource {
  target          = azurerm_virtual_network.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/vnet-aro-dev" }
}
override_resource {
  target          = azurerm_route_table.finance
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/routeTables/aro-rt" }
}
override_resource {
  target          = azurerm_subnet.master
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/vnet-aro-dev/subnets/master" }
}
override_resource {
  target          = azurerm_subnet.worker
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/vnet-aro-dev/subnets/worker" }
}
run "financial_profile" {
  command = plan
  variables {
    financial_services = {
      hub_vnet_id               = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/virtualNetworks/platform"
      firewall_private_ip       = "10.18.0.4"
      cluster_principal_id      = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
      aro_provider_principal_id = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
    }
  }
  assert {
    condition     = length(azurerm_role_assignment.finance_network) == 2 && length(azurerm_subnet_route_table_association.finance) == 2 && one(azurerm_route_table.finance[0].route).next_hop_in_ip_address == var.financial_services.firewall_private_ip && azapi_resource.hub_to_spoke[0].parent_id == var.financial_services.hub_vnet_id
    error_message = "The module must have the same two network principals, two routed subnets and cross-subscription return peering."
  }
}
