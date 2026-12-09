mock_provider "azurerm" {
  mock_resource "azurerm_web_application_firewall_policy" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/test/providers/Microsoft.Network/applicationGatewayWebApplicationFirewallPolicies/test" }
  }
}
mock_provider "random" {}

variables {
  project_name = "audit"
}

run "standalone_waf" {
  command = plan

  assert {
    condition = (
      azurerm_application_gateway.main.firewall_policy_id == azurerm_web_application_firewall_policy.main.id &&
      length(azurerm_application_gateway.main.waf_configuration) == 0 &&
      one(azurerm_web_application_firewall_policy.main.policy_settings).mode == "Prevention" &&
      one(one(azurerm_web_application_firewall_policy.main.managed_rules).managed_rule_set).version == "3.2" &&
      one(azurerm_web_application_firewall_policy.main.policy_settings).request_body_check &&
      one(azurerm_web_application_firewall_policy.main.policy_settings).max_request_body_size_in_kb == 128 &&
      one(azurerm_web_application_firewall_policy.main.policy_settings).file_upload_limit_in_mb == 100
    )
    error_message = "The WAF_v2 gateway must use the standalone OWASP 3.2 Prevention policy and retain request limits."
  }
}
