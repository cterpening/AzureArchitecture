mock_provider "azurerm" {}
variables {
  name                       = "plm"
  resource_group_name        = "plm-rg"
  location                   = "eastus2"
  address_space              = "10.80.0.0/16"
  gateway_cidr               = "10.70.1.0/24"
  web_cidr                   = "10.80.1.0/24"
  enterprise_cidr            = "10.80.2.0/24"
  database_cidr              = "10.80.3.0/24"
  enterprise_port            = 19756
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log"
}
run "three_tier_spoke" {
  command = plan
  assert {
    condition = (
      length(azurerm_subnet_network_security_group_association.tier) == 3 &&
      length(azurerm_monitor_diagnostic_setting.nsg) == 3 &&
      alltrue([for key, nsg in azurerm_network_security_group.tier :
        length(nsg.security_rule) == 2 && alltrue([for rule in nsg.security_rule :
          rule.direction == "Inbound" && rule.destination_address_prefix == local.tiers[key].subnet && rule.destination_port_range == tostring(local.tiers[key].port) &&
          (rule.priority == 200 ? (rule.access == "Allow" && rule.source_address_prefix == local.tiers[key].source) : (rule.priority == 210 && rule.access == "Deny" && rule.source_address_prefix == "*"))
      ])]) &&
      local.tiers.web.source == var.gateway_cidr && local.tiers.enterprise.source == var.web_cidr && local.tiers.database.source == var.enterprise_cidr &&
      local.tiers.database.port == 1433 && local.tiers.web.port == 443 && local.tiers.enterprise.port == var.enterprise_port
    )
    error_message = "Protect every selected listener with an explicit caller and lower-priority deny on the appropriate subnet."
  }
}
run "invalid_enterprise_port" {
  command = plan
  variables { enterprise_port = 65536 }
  expect_failures = [var.enterprise_port]
}
