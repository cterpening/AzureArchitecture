# Exercise the published modules with mocked Azure providers. Give resources that
# cross module boundaries realistic IDs so plans can verify their relationships.
mock_provider "azurerm" {
  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test" }
  }

  mock_resource "azurerm_log_analytics_workspace" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.OperationalInsights/workspaces/log-hub-spoke-topology-prod" }
  }

  mock_resource "azurerm_firewall" {
    override_during = plan
    defaults = {
      id               = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/azureFirewalls/afw-hub-prod"
      ip_configuration = { private_ip_address = "10.0.1.4" }
    }
  }
}

mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}

mock_provider "random" {}

variables {
  resource_group_name = "rg-hub-spoke-test"
}

override_resource {
  target          = module.hub.azapi_resource.vnet
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/virtualNetworks/vnet-hub-prod" }
}

run "default_hub_spokes_and_egress" {
  command = plan

  override_resource {
    target          = module.spoke["app1"].azapi_resource.vnet
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/virtualNetworks/vnet-spoke-app1-prod" }
  }

  override_resource {
    target          = module.spoke["app2"].azapi_resource.vnet
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/virtualNetworks/vnet-spoke-app2-prod" }
  }

  override_resource {
    target          = azurerm_network_security_group.hub_shared_services
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/networkSecurityGroups/hub-nsg" }
  }

  override_resource {
    target          = azurerm_network_security_group.spoke["app1"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/networkSecurityGroups/app1-nsg" }
  }

  override_resource {
    target          = azurerm_network_security_group.spoke["app2"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/networkSecurityGroups/app2-nsg" }
  }

  override_resource {
    target          = azurerm_route_table.spoke["app1"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/routeTables/app1-rt" }
  }

  override_resource {
    target          = azurerm_route_table.spoke["app2"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/routeTables/app2-rt" }
  }

  assert {
    condition = (
      module.hub.name == "vnet-hub-prod" && module.hub.address_spaces == toset(["10.0.0.0/16"]) &&
      toset([for subnet in values(module.hub.subnets) : subnet.name]) == toset(["GatewaySubnet", "AzureFirewallSubnet", "AzureBastionSubnet", "shared-services"]) &&
      keys(module.spoke) == ["app1", "app2"] && alltrue([for spoke in var.spokes :
        module.spoke[spoke.name].name == spoke.vnet_name &&
        module.spoke[spoke.name].address_spaces == toset([spoke.address_space]) &&
        module.spoke[spoke.name].subnets["workload"].name == spoke.subnet_name
      ])
    )
    error_message = "The AVMs must create the hub with its four designated subnets and a separate VNet and workload subnet for each spoke."
  }

  assert {
    condition = (
      module.hub.subnets["shared_services"].resource.body.properties.networkSecurityGroup.id == azurerm_network_security_group.hub_shared_services.id &&
      alltrue([for name, spoke in module.spoke :
        spoke.subnets["workload"].resource.body.properties.networkSecurityGroup.id == azurerm_network_security_group.spoke[name].id &&
        spoke.subnets["workload"].resource.body.properties.routeTable.id == azurerm_route_table.spoke[name].id
      ])
    )
    error_message = "The shared services subnet must use its hub NSG, and each AVM workload subnet must attach its own NSG and route table."
  }

  assert {
    condition = alltrue([for name, spoke in module.spoke :
      azurerm_virtual_network_peering.hub_to_spoke[name].virtual_network_name == module.hub.name &&
      azurerm_virtual_network_peering.hub_to_spoke[name].remote_virtual_network_id == spoke.resource_id &&
      azurerm_virtual_network_peering.spoke_to_hub[name].virtual_network_name == spoke.name &&
      azurerm_virtual_network_peering.spoke_to_hub[name].remote_virtual_network_id == module.hub.resource_id &&
      azurerm_virtual_network_peering.hub_to_spoke[name].allow_forwarded_traffic &&
      azurerm_virtual_network_peering.spoke_to_hub[name].allow_forwarded_traffic
    ])
    error_message = "Each peering must reference the opposite AVM VNet and permit forwarded traffic in both directions."
  }

  assert {
    condition = (
      length(azurerm_firewall.hub) == 1 && length(azurerm_public_ip.firewall) == 1 &&
      keys(azurerm_route_table.spoke) == keys(module.spoke) &&
      alltrue([for table in azurerm_route_table.spoke :
        one(table.route).address_prefix == "0.0.0.0/0" && one(table.route).next_hop_type == "VirtualAppliance" &&
        one(table.route).next_hop_in_ip_address == "10.0.1.4"
      ])
    )
    error_message = "Default egress requires a firewall with its public IP and a virtual-appliance default route for each spoke."
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_monitor_diagnostic_setting.hub[0].target_resource_id == module.hub.resource_id &&
      azurerm_monitor_diagnostic_setting.main[0].target_resource_id == azurerm_firewall.hub[0].id &&
      one(azurerm_monitor_diagnostic_setting.hub[0].enabled_log).category == "VMProtectionAlerts" &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "allLogs" &&
      alltrue([for setting in [azurerm_monitor_diagnostic_setting.hub[0], azurerm_monitor_diagnostic_setting.main[0]] :
        setting.log_analytics_workspace_id == azurerm_log_analytics_workspace.main[0].id &&
        one(setting.enabled_metric).category == "AllMetrics"
      ])
    )
    error_message = "Monitoring must create the workspace, collect hub protection alerts and collect firewall logs."
  }
}

run "firewall_disabled_keeps_hub_monitoring" {
  command = plan
  variables { enable_firewall = false }

  assert {
    condition = (
      !contains(keys(module.hub.subnets), "firewall") && length(azurerm_firewall.hub) == 0 &&
      length(azurerm_public_ip.firewall) == 0 && length(azurerm_route_table.spoke) == 0 &&
      alltrue([for spoke in module.spoke : spoke.subnets["workload"].resource.body.properties.routeTable == null]) &&
      length(azurerm_monitor_diagnostic_setting.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 1 && length(azurerm_monitor_diagnostic_setting.hub) == 1
    )
    error_message = "Disabling the firewall must remove its subnet, public IP, diagnostics and routing, while retaining monitored hub and spoke networking."
  }
}

run "monitoring_disabled_keeps_firewall_and_routes" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.hub) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_firewall.hub) == 1 &&
      contains(keys(module.hub.subnets), "firewall") && keys(azurerm_route_table.spoke) == ["app1", "app2"]
    )
    error_message = "Disabling monitoring must omit the workspace and both diagnostic settings while preserving the routed topology."
  }
}

run "custom_spoke_and_gateway_options" {
  command = plan

  override_resource {
    target          = azurerm_network_security_group.spoke["ops"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/networkSecurityGroups/vnet-operations-workload-nsg" }
  }

  override_resource {
    target          = azurerm_route_table.spoke["ops"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub-spoke-test/providers/Microsoft.Network/routeTables/vnet-operations-rt" }
  }

  variables {
    enable_gateway_transit          = true
    allow_gateway_transit_to_spokes = true
    enable_resource_lock            = true
    firewall_sku_tier               = "Premium"
    log_retention_days              = 60
    spokes = [{
      name          = "ops"
      vnet_name     = "vnet-operations"
      address_space = "10.30.0.0/16"
      subnet_name   = "management"
      subnet_prefix = "10.30.1.0/24"
      tags          = { Workload = "Operations" }
    }]
  }

  assert {
    condition = (
      keys(module.spoke) == ["ops"] && module.spoke["ops"].name == "vnet-operations" &&
      module.spoke["ops"].resource.tags["Workload"] == "Operations" &&
      module.spoke["ops"].resource.tags["Owner"] == var.tags["Owner"] &&
      module.spoke["ops"].subnets["workload"].name == "management" &&
      module.spoke["ops"].subnets["workload"].resource.body.properties.addressPrefix == "10.30.1.0/24" &&
      module.spoke["ops"].subnets["workload"].resource.body.properties.networkSecurityGroup.id == azurerm_network_security_group.spoke["ops"].id &&
      module.spoke["ops"].subnets["workload"].resource.body.properties.routeTable.id == azurerm_route_table.spoke["ops"].id &&
      azurerm_virtual_network_peering.hub_to_spoke["ops"].allow_gateway_transit &&
      azurerm_virtual_network_peering.spoke_to_hub["ops"].use_remote_gateways &&
      azurerm_management_lock.resource_group[0].lock_level == "CanNotDelete" &&
      azurerm_firewall.hub[0].sku_tier == "Premium" &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 60
    )
    error_message = "Custom spoke naming, tags, gateway transit, firewall tier, retention and the deletion lock must reach the corresponding resources."
  }
}

run "named_spokes_direct" {
  command = plan
  variables {
    enable_firewall  = false
    spoke_connection = { source = "app1", destination = "app2", mode = "direct" }
  }
  assert {
    condition = (
      one(azurerm_virtual_network_peering.direct_outbound).name == "direct-to-app2" &&
      one(azurerm_virtual_network_peering.direct_return).name == "direct-to-app1" &&
      alltrue([for p in concat(azurerm_virtual_network_peering.direct_outbound, azurerm_virtual_network_peering.direct_return) : p.allow_virtual_network_access && !p.allow_forwarded_traffic]) &&
      length(azurerm_firewall_network_rule_collection.inter_spoke) == 0
    )
    error_message = "Direct mode must peer only the named spokes in both directions without a transit appliance."
  }
}

run "named_spokes_inspected" {
  command = plan
  variables {
    spoke_connection = { source = "app1", destination = "app2", mode = "firewall" }
  }
  assert {
    condition = (
      length(azurerm_virtual_network_peering.direct_outbound) == 0 && length(azurerm_virtual_network_peering.direct_return) == 0 &&
      alltrue([for name, rt in azurerm_route_table.spoke : length([
        for r in rt.route : r if r.name == "inspect-to-${name == "app1" ? "app2" : "app1"}" &&
        r.address_prefix == (name == "app1" ? "10.2.0.0/16" : "10.1.0.0/16") &&
        r.next_hop_type == "VirtualAppliance" && r.next_hop_in_ip_address == "10.0.1.4"
      ]) == 1]) &&
      one(azurerm_firewall_network_rule_collection.inter_spoke).action == "Allow" &&
      one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).source_addresses == tolist(["10.1.1.0/24"]) &&
      one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).destination_addresses == tolist(["10.2.1.0/24"]) &&
      toset(one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).protocols) == toset(["TCP"]) &&
      toset(one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).destination_ports) == toset(["443"])
    )
    error_message = "Inspected mode requires two specific appliance routes and a directional TCP/443 firewall permission."
  }
}

run "reject_inspection_without_firewall" {
  command = plan
  variables {
    enable_firewall  = false
    spoke_connection = { source = "app1", destination = "app2", mode = "firewall" }
  }
  expect_failures = [azurerm_resource_group.network]
}
