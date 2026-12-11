mock_provider "azurerm" {
  mock_resource "azurerm_web_application_firewall_policy" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/test/providers/Microsoft.Network/applicationGatewayWebApplicationFirewallPolicies/test" }
  }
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
  assert {
    condition = (
      length(azurerm_firewall.inspection) == 0 &&
      length(azurerm_linux_virtual_machine.backend) == 0 &&
      length(azurerm_route_table.inspected) == 0 &&
      length(azurerm_web_application_firewall_policy.main.custom_rules) == 0
    )
    error_message = "The standard gateway deployment must keep its existing topology."
  }
}

run "gateway_then_firewall" {
  command = plan
  variables {
    inspected_backend_ssh_public_key = file("../../../scripts/fixtures/terraform-test.pub")
  }
  override_resource {
    target          = azurerm_firewall.inspection[0]
    override_during = plan
    values = {
      id               = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/test/providers/Microsoft.Network/azureFirewalls/test"
      ip_configuration = { private_ip_address = "10.0.2.6" }
    }
  }

  assert {
    condition = (
      azurerm_application_gateway.main.firewall_policy_id == azurerm_web_application_firewall_policy.main.id &&
      one(one(azurerm_application_gateway.main.backend_address_pool).ip_addresses) == "10.0.3.4" &&
      one(azurerm_application_gateway.main.backend_http_settings).port == 80 &&
      one(azurerm_web_application_firewall_policy.main.custom_rules).action == "Block" &&
      one(one(one(azurerm_web_application_firewall_policy.main.custom_rules).match_conditions).match_values) == "/blocked" &&
      one(azurerm_firewall_network_rule_collection.gateway_http).action == "Allow" &&
      one(one(one(azurerm_firewall_network_rule_collection.gateway_http).rule).source_addresses) == "10.0.1.0/24" &&
      one(one(one(azurerm_firewall_network_rule_collection.gateway_http).rule).destination_addresses) == "10.0.3.4" &&
      one(one(one(azurerm_firewall_network_rule_collection.gateway_http).rule).destination_ports) == "80" &&
      one(one(one(azurerm_firewall_network_rule_collection.gateway_http).rule).protocols) == "TCP" &&
      one(one(azurerm_network_interface.backend).ip_configuration).private_ip_address == "10.0.3.4" &&
      one(azurerm_linux_virtual_machine.backend).disable_password_authentication
    )
    error_message = "Forward HTTP to the private backend through the gateway-only firewall rule and enforce the blocked path at WAF."
  }
  assert {
    condition = (
      one(azurerm_route_table.inspected["gateway"].route).address_prefix == "10.0.3.0/24" &&
      toset([for route in azurerm_route_table.inspected["backend"].route : route.address_prefix]) == toset(["10.0.1.0/24", "0.0.0.0/0"]) &&
      alltrue(flatten([for table in azurerm_route_table.inspected : [for route in table.route :
        route.next_hop_type == "VirtualAppliance" && route.next_hop_in_ip_address == "10.0.2.6"
      ]])) &&
      length(azurerm_subnet_route_table_association.inspected) == 2 &&
      length(azurerm_subnet_network_security_group_association.backend) == 1 &&
      length([for rule in one(azurerm_network_security_group.backend).security_rule : rule if rule.priority == 110 && rule.access == "Deny" && rule.source_address_prefix == "*"]) == 1
    )
    error_message = "Both directions must traverse the firewall's assigned address and the backend must deny direct access."
  }
}
