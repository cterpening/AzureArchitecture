mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {}

override_resource {
  target          = module.vnet_network["hub"].azapi_resource.vnet
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dualstack-dev/providers/Microsoft.Network/virtualNetworks/vnet-dualstack-dev-hub" }
}

override_resource {
  target          = azurerm_network_security_group.subnet["hub"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dualstack-dev/providers/Microsoft.Network/networkSecurityGroups/nsg-dualstack-dev-hub" }
}

override_resource {
  target          = azurerm_subnet.workload["hub"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dualstack-dev/providers/Microsoft.Network/virtualNetworks/vnet-dualstack-dev-hub/subnets/snet-workload" }
}

override_resource {
  target          = module.vnet_network["spoke"].azapi_resource.vnet
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dualstack-dev/providers/Microsoft.Network/virtualNetworks/vnet-dualstack-dev-spoke" }
}

override_resource {
  target          = azurerm_network_security_group.subnet["spoke"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dualstack-dev/providers/Microsoft.Network/networkSecurityGroups/nsg-dualstack-dev-spoke" }
}

override_resource {
  target          = azurerm_subnet.workload["spoke"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dualstack-dev/providers/Microsoft.Network/virtualNetworks/vnet-dualstack-dev-spoke/subnets/snet-workload" }
}

run "private_peered_foundation" {
  command = plan

  assert {
    condition = (
      toset(module.vnet_network["hub"].address_spaces) == toset(["10.42.0.0/20", "fd42:617a:7572::/56"]) &&
      toset(module.vnet_network["spoke"].address_spaces) == toset(["10.42.16.0/20", "fd42:617a:7572:100::/56"]) &&
      alltrue([for role, expected in { hub = ["10.42.0.0/24", "fd42:617a:7572::/64"], spoke = ["10.42.16.0/24", "fd42:617a:7572:100::/64"] } :
        toset(azurerm_subnet.workload[role].address_prefixes) == toset(expected) &&
        !azurerm_subnet.workload[role].default_outbound_access_enabled &&
        azurerm_subnet_network_security_group_association.workload[role].network_security_group_id == azurerm_network_security_group.subnet[role].id &&
        azurerm_subnet_network_security_group_association.workload[role].subnet_id == azurerm_subnet.workload[role].id
      ])
    )
    error_message = "Each VNet must contain its own private dual-stack subnet protected by its own NSG."
  }

  assert {
    condition = (
      azurerm_virtual_network_peering.hub_to_spoke.virtual_network_name == "vnet-dualstack-dev-hub" &&
      azurerm_virtual_network_peering.hub_to_spoke.remote_virtual_network_id == module.vnet_network["spoke"].resource_id &&
      azurerm_virtual_network_peering.spoke_to_hub.virtual_network_name == "vnet-dualstack-dev-spoke" &&
      azurerm_virtual_network_peering.spoke_to_hub.remote_virtual_network_id == module.vnet_network["hub"].resource_id &&
      alltrue([for link in [azurerm_virtual_network_peering.hub_to_spoke, azurerm_virtual_network_peering.spoke_to_hub] :
        link.allow_virtual_network_access && !link.allow_forwarded_traffic && !link.allow_gateway_transit && !link.use_remote_gateways
      ])
    )
    error_message = "Create both peering directions with direct VNet access and no transit."
  }

  assert {
    condition = (
      length(azurerm_linux_virtual_machine.probe) == 0 && length(azurerm_network_interface.probe) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 1 && azurerm_log_analytics_workspace.main[0].retention_in_days == 30 &&
      alltrue([for role in ["hub", "spoke"] :
        azurerm_monitor_diagnostic_setting.network[role].target_resource_id == module.vnet_network[role].resource_id &&
        azurerm_monitor_diagnostic_setting.security[role].target_resource_id == azurerm_network_security_group.subnet[role].id &&
        toset([for log in azurerm_monitor_diagnostic_setting.network[role].enabled_log : log.category]) == toset(["VMProtectionAlerts"]) &&
        toset([for log in azurerm_monitor_diagnostic_setting.security[role].enabled_log : log.category]) == toset(["NetworkSecurityGroupEvent", "NetworkSecurityGroupRuleCounter"])
      ])
    )
    error_message = "The default collects VNet and NSG diagnostics without creating probe VMs."
  }
}

run "alternate_ranges_two_private_probes" {
  command = plan
  variables {
    ipv4_cidr            = "172.27.0.0/16"
    ipv6_cidr            = "fd11:2233:4455::/48"
    enable_monitoring    = false
    probe_ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQD///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////// mock-provider-test-only"
    probe_admin_username = "labuser"
    tags                 = { Owner = "lab" }
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.network) == 0 && length(azurerm_monitor_diagnostic_setting.security) == 0 &&
      length(azurerm_linux_virtual_machine.probe) == 2 && length(azurerm_network_interface.probe) == 2 &&
      alltrue([for role, expected in { hub = ["172.27.0.10", "fd11:2233:4455::a"], spoke = ["172.27.16.10", "fd11:2233:4455:100::a"] } :
        alltrue([for i, ip in azurerm_network_interface.probe[role].ip_configuration :
          ip.private_ip_address == expected[i] && ip.private_ip_address_allocation == "Static" &&
          ip.private_ip_address_version == ["IPv4", "IPv6"][i] && ip.primary == (i == 0) &&
          ip.public_ip_address_id == null && ip.subnet_id == azurerm_subnet.workload[role].id
        ]) && length(azurerm_network_interface.probe[role].ip_configuration) == 2
      ])
    )
    error_message = "Alternate ranges must give both private NICs a primary IPv4 and a secondary IPv6 address even with monitoring off."
  }

  assert {
    condition = alltrue([for role, peer in { hub = "spoke", spoke = "hub" } :
      azurerm_linux_virtual_machine.probe[role].identity[0].type == "SystemAssigned" &&
      azurerm_linux_virtual_machine.probe[role].tags["DataClassification"] == "Internal" &&
      azurerm_linux_virtual_machine.probe[role].disable_password_authentication &&
      azurerm_linux_virtual_machine.probe[role].admin_username == "labuser" &&
      azurerm_linux_virtual_machine.probe[role].tags["Owner"] == "lab" &&
      azurerm_linux_virtual_machine.probe[role].source_image_reference[0].sku == "13-gen2" &&
      length(azurerm_linux_virtual_machine.probe[role].boot_diagnostics) == 1 &&
      alltrue([for addr in values(output.probe_addresses[peer]) :
        strcontains(base64decode(azurerm_linux_virtual_machine.probe[role].custom_data), addr)
      ]) &&
      length(azurerm_network_security_group.subnet[role].security_rule) == 3 &&
      alltrue([for family, priority in { ipv4 = 100, ipv6 = 110 } :
        anytrue([for rule in azurerm_network_security_group.subnet[role].security_rule :
          rule.priority == priority && rule.direction == "Inbound" && rule.access == "Allow" && rule.protocol == "Tcp" &&
          rule.source_address_prefix == output.subnet_prefixes[peer][family] && rule.destination_address_prefix == output.subnet_prefixes[role][family] &&
          rule.destination_port_range == "22"
        ])
        ]) && anytrue([for rule in azurerm_network_security_group.subnet[role].security_rule :
        rule.priority == 4000 && rule.access == "Deny" && rule.direction == "Inbound" && rule.source_address_prefix == "*" && rule.destination_port_range == "*"
      ])
    ])
    error_message = "Each VM must probe its peer under a matching family-specific SSH rule, and all other incoming traffic must be denied."
  }
}

run "reject_host_bits_in_ipv6_parent" {
  command = plan
  variables { ipv6_cidr = "fd11:2233:4455::7/48" }
  expect_failures = [var.ipv6_cidr]
}
