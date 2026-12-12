mock_provider "azurerm" {
  mock_data "azurerm_subnet" {
    defaults = { id = "/subscriptions/33333333-3333-3333-3333-333333333333/resourceGroups/sap-connectivity/providers/Microsoft.Network/virtualNetworks/hub/subnets/app-gateway" }
  }
}
variables {
  edge                  = jsondecode(file("tests/audit.tfvars.json")).edge
  backend_ca_der_base64 = jsondecode(file("tests/audit.tfvars.json")).backend_ca_der_base64
}
run "protected_sap_protocols" {
  command = plan
  assert {
    condition = (
      one(azurerm_application_gateway.sap.http_listener).protocol == "Https" &&
      one(azurerm_application_gateway.sap.backend_http_settings).protocol == "Https" &&
      one(azurerm_application_gateway.sap.backend_http_settings).host_name == var.edge.hostname &&
      contains(one(azurerm_application_gateway.sap.backend_http_settings).trusted_root_certificate_names, "sap-dispatcher-ca") &&
      one(azurerm_application_gateway.sap.probe).path == "/sap/public/ping" &&
      toset(one(azurerm_application_gateway.sap.backend_address_pool).ip_addresses) == toset(var.edge.dispatcher_ips) &&
      one(azurerm_web_application_firewall_policy.sap.policy_settings).mode == "Prevention" &&
      azurerm_role_assignment.certificate.scope == var.edge.secret_resource_id &&
      azurerm_role_assignment.certificate.role_definition_name == "Key Vault Secrets User" &&
      azurerm_monitor_diagnostic_setting.gateway.log_analytics_workspace_id == var.edge.workspace_id
    )
    error_message = "Fiori must use WAF prevention, TLS on both hops, private dispatchers, trusted backend CA and certificate-scoped access."
  }
  assert {
    condition = (
      one(one(azurerm_firewall_policy_rule_collection_group.sap.nat_rule_collection).rule).translated_address == var.edge.router_ip &&
      toset(one(one(azurerm_firewall_policy_rule_collection_group.sap.nat_rule_collection).rule).source_addresses) == toset(var.edge.vendor_networks) &&
      tostring(one(one(azurerm_firewall_policy_rule_collection_group.sap.nat_rule_collection).rule).translated_port) == "3299" &&
      toset(one(one(azurerm_firewall_policy_rule_collection_group.sap.application_rule_collection).rule).destination_fqdns) == toset(var.edge.btp_hosts) &&
      toset(one(one(azurerm_firewall_policy_rule_collection_group.sap.application_rule_collection).rule).source_addresses) == toset([var.edge.connector_ip]) &&
      length(one(azurerm_firewall_policy_rule_collection_group.sap.network_rule_collection).rule) == 3
    )
    error_message = "Keep SAP support SNC, application access and BTP HTTPS restricted to their respective hosts."
  }
}
run "reject_public_support" {
  command = plan
  variables { edge = merge(jsondecode(file("tests/audit.tfvars.json")).edge, { vendor_networks = ["0.0.0.0/0"] }) }
  expect_failures = [var.edge]
}
run "reject_wildcard_btp" {
  command = plan
  variables { edge = merge(jsondecode(file("tests/audit.tfvars.json")).edge, { btp_hosts = ["*.example.com"] }) }
  expect_failures = [var.edge]
}
run "reject_duplicate_dispatchers" {
  command = plan
  variables { edge = merge(jsondecode(file("tests/audit.tfvars.json")).edge, { dispatcher_ips = ["10.64.64.32", "10.64.64.32"] }) }
  expect_failures = [var.edge]
}
run "reject_other_certificate" {
  command = plan
  variables { edge = merge(jsondecode(file("tests/audit.tfvars.json")).edge, { secret_uri = "https://other.vault.azure.net/secrets/fiori-tls/" }) }
  expect_failures = [var.edge]
}
