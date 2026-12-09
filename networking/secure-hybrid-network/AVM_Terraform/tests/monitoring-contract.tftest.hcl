mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {
}

variables {
  on_premises_gateway_ip = "192.0.2.1"
  vpn_shared_key         = "Mock-Provider-Test-Only-92!"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_network_watcher.main) == 1
    error_message = "Unexpected monitoring dependencies in default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_network_watcher.main) == 0
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}

run "existing_flow_logs_without_watcher" {
  command = plan
  variables {
    enable_network_watcher = false
    enable_nsg_flow_logs   = true
  }
  assert {
    condition     = length(azurerm_network_watcher_flow_log.dmz) == 0 && length(azurerm_network_watcher_flow_log.internal) == 0 && length(azurerm_storage_account.flow_logs) == 1
    error_message = "Disabling the watcher must remove both legacy log definitions and retain their storage."
  }
}

run "active_active_bgp" {
  command = plan
  variables {
    enable_active_active_vpn = true
    enable_bgp               = true
    bgp_asn                  = 65001
    vpn_gateway_sku          = "VpnGw2AZ"
    vpn_gateway_generation   = "Generation2"
  }

  assert {
    condition = (
      azurerm_virtual_network_gateway.vpn.active_active &&
      azurerm_virtual_network_gateway.vpn.enable_bgp &&
      length(azurerm_virtual_network_gateway.vpn.ip_configuration) == 2 &&
      one(azurerm_virtual_network_gateway.vpn.bgp_settings).asn == 65001 &&
      length(azurerm_public_ip.vpn_gateway_secondary) == 1 &&
      toset(azurerm_public_ip.vpn_gateway_secondary[0].zones) == toset(["1", "2", "3"])
    )
    error_message = "Active-active routing needs two zone-redundant IPs and the selected BGP ASN."
  }
}
