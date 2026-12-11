mock_provider "azurerm" {}

variables {
  location            = "eastus"
  resource_group_name = "test"
  vnet_name           = "vnet-test"
}

override_resource {
  target          = azurerm_network_security_group.tier["web"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/web" }
}

override_resource {
  target          = azurerm_network_security_group.tier["app"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/app" }
}

override_resource {
  target          = azurerm_network_security_group.tier["data"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/data" }
}

override_resource {
  target          = azurerm_network_security_group.tier["management"]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/management" }
}

run "default_tiers" {
  command = plan
  assert {
    condition = (
      length(azurerm_network_security_group.tier) == 4 &&
      length(azurerm_virtual_network.main.subnet) == 4 &&
      alltrue([for tier, expected in { web = 8, app = 7, data = 4, management = 3 } : length(azurerm_network_security_group.tier[tier].security_rule) == expected]) &&
      alltrue([for s in azurerm_virtual_network.main.subnet : s.security_group == azurerm_network_security_group.tier[trimsuffix(s.name, "-subnet")].id]) &&
      alltrue([for s in azurerm_virtual_network.main.subnet : toset([for endpoint in s.service_endpoint : endpoint.service]) == {
        web        = toset(["Microsoft.Storage", "Microsoft.KeyVault", "Microsoft.ServiceBus", "Microsoft.EventHub"])
        app        = toset(["Microsoft.Storage", "Microsoft.Sql", "Microsoft.KeyVault", "Microsoft.ServiceBus"])
        data       = toset(["Microsoft.Storage", "Microsoft.Sql", "Microsoft.KeyVault"])
        management = toset(["Microsoft.KeyVault"])
      }[trimsuffix(s.name, "-subnet")]]) &&
      alltrue([for r in azurerm_network_security_group.tier["web"].security_rule : r.access == "Allow" if contains(["AllowHTTPSInbound", "AllowHTTPInbound"], r.name)]) &&
      one([for r in azurerm_network_security_group.tier["management"].security_rule : r.access if r.name == "AllowRDPFromSpecificIP"]) == "Deny" &&
      length(azurerm_monitor_diagnostic_setting.nsg) == 0 && length(azurerm_network_watcher_flow_log.existing) == 0
    )
    error_message = "Each tier must have its own NSG, endpoints and default ingress policy."
  }
}

run "private_web_and_monitoring" {
  command = plan
  variables {
    allow_internet_to_web      = false
    management_source_ip       = "192.0.2.8/32"
    enable_service_endpoints   = false
    custom_dns_servers         = ["10.0.10.4"]
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
    ddos_protection_plan_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/ddosProtectionPlans/test"
    legacy_nsg_flow_logs = {
      network_watcher_name                = "existing-watcher"
      network_watcher_resource_group_name = "test"
      storage_account_id                  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/test"
      workspace_guid                      = "00000000-0000-0000-0000-000000000002"
      workspace_region                    = "eastus"
    }
  }
  assert {
    condition = (
      alltrue([for rule in azurerm_network_security_group.tier["web"].security_rule : rule.access == "Deny" if contains(["AllowHTTPSInbound", "AllowHTTPInbound"], rule.name)]) &&
      one([for r in azurerm_network_security_group.tier["management"].security_rule : r.source_address_prefix if r.name == "AllowRDPFromSpecificIP" && r.access == "Allow"]) == var.management_source_ip &&
      alltrue([for s in azurerm_virtual_network.main.subnet : length(s.service_endpoint) == 0]) &&
      one(azurerm_virtual_network.main.ddos_protection_plan).id == var.ddos_protection_plan_id &&
      length(azurerm_monitor_diagnostic_setting.nsg) == 4 && length(azurerm_network_watcher_flow_log.existing) == 2 &&
      alltrue([for k, config in azurerm_monitor_diagnostic_setting.nsg : config.target_resource_id == azurerm_network_security_group.tier[k].id])
    )
    error_message = "Require private web rules, trusted management IP, optional DDoS, service endpoint opt-out and scoped exports."
  }
}
