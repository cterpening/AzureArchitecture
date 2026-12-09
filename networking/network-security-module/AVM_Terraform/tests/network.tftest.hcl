mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test" }
  }
}

variables {
  location            = "eastus"
  resource_group_name = "test"
  vnet_name           = "vnet-test"
}

override_resource {
  target          = module.nsg_tier["web"].azapi_resource.this
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/web" }
}

override_resource {
  target          = module.nsg_tier["app"].azapi_resource.this
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/app" }
}

override_resource {
  target          = module.nsg_tier["data"].azapi_resource.this
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/data" }
}

override_resource {
  target          = module.nsg_tier["management"].azapi_resource.this
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/management" }
}

run "default_tiers" {
  command = plan
  assert {
    condition = (
      length(module.nsg_tier) == 4 &&
      length(azurerm_virtual_network.main.subnet) == 4 &&
      alltrue([for tier, expected in { web = 8, app = 7, data = 4, management = 3 } : length(module.nsg_tier[tier].security_rules) == expected]) &&
      alltrue([for s in azurerm_virtual_network.main.subnet : s.security_group == module.nsg_tier[trimsuffix(s.name, "-subnet")].resource_id && length(s.service_endpoints) > 0]) &&
      alltrue([for r in module.nsg_tier["web"].security_rules : r.access == "Allow" if contains(["AllowHTTPSInbound", "AllowHTTPInbound"], r.name)]) &&
      one([for r in module.nsg_tier["management"].security_rules : r.access if r.name == "AllowRDPFromSpecificIP"]) == "Deny" &&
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
      alltrue([for rule in module.nsg_tier["web"].security_rules : rule.access == "Deny" if contains(["AllowHTTPSInbound", "AllowHTTPInbound"], rule.name)]) &&
      one([for r in module.nsg_tier["management"].security_rules : r.source_address_prefix if r.name == "AllowRDPFromSpecificIP" && r.access == "Allow"]) == var.management_source_ip &&
      alltrue([for s in azurerm_virtual_network.main.subnet : length(s.service_endpoints) == 0]) &&
      one(azurerm_virtual_network.main.ddos_protection_plan).id == var.ddos_protection_plan_id &&
      length(azurerm_monitor_diagnostic_setting.nsg) == 4 && length(azurerm_network_watcher_flow_log.existing) == 2 &&
      alltrue([for k, config in azurerm_monitor_diagnostic_setting.nsg : config.target_resource_id == module.nsg_tier[k].resource_id])
    )
    error_message = "Require private web rules, trusted management IP, optional DDoS, service endpoint opt-out and scoped exports."
  }
}
