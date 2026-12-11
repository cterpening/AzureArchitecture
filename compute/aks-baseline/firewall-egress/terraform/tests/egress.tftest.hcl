mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000002" }
  }
  mock_resource "azurerm_firewall" {
    override_during = plan
    defaults = {
      id               = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/azureFirewalls/hub"
      ip_configuration = { private_ip_address = "10.60.0.5" }
    }
  }
}

run "private_cluster_platform_only" {
  command = plan

  assert {
    condition = (
      azurerm_kubernetes_cluster.private.private_cluster_enabled &&
      azurerm_kubernetes_cluster.private.local_account_disabled &&
      !azurerm_kubernetes_cluster.private.private_cluster_public_fqdn_enabled &&
      one(azurerm_kubernetes_cluster.private.network_profile).outbound_type == "userDefinedRouting" &&
      one(azurerm_kubernetes_cluster.private.network_profile).network_plugin_mode == "overlay" &&
      one(azurerm_route_table.nodes.route).address_prefix == "0.0.0.0/0" &&
      one(azurerm_route_table.nodes.route).next_hop_type == "VirtualAppliance" &&
      one(azurerm_route_table.nodes.route).next_hop_in_ip_address == "10.60.0.5" &&
      azurerm_virtual_network_peering.hub_to_spoke.allow_forwarded_traffic &&
      azurerm_virtual_network_peering.spoke_to_hub.allow_forwarded_traffic
    )
    error_message = "Private overlay AKS must route via the hub firewall over two forwarded-traffic peerings."
  }
  assert {
    condition = (
      one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).action == "Allow" &&
      one(one(one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule).destination_fqdn_tags) == "AzureKubernetesService" &&
      one(one(one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule).source_addresses) == "10.61.1.0/24" &&
      toset([for p in one(one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule).protocols : "${p.type}/${p.port}"]) == toset(["Http/80", "Https/443"]) &&
      length(azurerm_role_assignment.network) == 2 &&
      one(one(azurerm_monitor_diagnostic_setting.firewall).enabled_log).category == "AZFWApplicationRule"
    )
    error_message = "Default egress must allow only the managed AKS platform rule and collect the firewall decision logs."
  }
}

run "workload_https_only" {
  command = plan
  variables {
    workload_https_hosts = ["api.example.com"]
    enable_monitoring    = false
  }
  assert {
    condition = (
      length(one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule) == 2 &&
      alltrue([for r in one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule :
        toset(r.destination_fqdns) == toset(["api.example.com"]) && one(r.source_addresses) == "10.61.1.0/24" &&
        one(r.protocols).type == "Https" && one(r.protocols).port == 443 if r.name == "workload-https"
      ]) &&
      length([for r in one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule : r.name if r.name == "workload-https"]) == 1 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.firewall) == 0
    )
    error_message = "Only the supplied workload host may be added over TLS and monitoring must remain optional."
  }
}

run "reject_wildcard_egress" {
  command = plan
  variables { workload_https_hosts = ["*.example.com"] }
  expect_failures = [var.workload_https_hosts]
}
