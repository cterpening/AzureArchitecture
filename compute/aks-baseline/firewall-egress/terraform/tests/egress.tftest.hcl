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

run "isolated_silk_clone" {
  command = plan
  variables {
    silk_placement = { source_sql_ip = "10.91.2.4", clone_sql_ip = "10.91.3.4", zone = "2" }
  }
  assert {
    condition = (
      one(azurerm_kubernetes_cluster_node_pool.silk[0].zones) == "2" &&
      azurerm_kubernetes_cluster_node_pool.silk[0].node_labels.workload == "silk-inference" &&
      length([for r in azurerm_route_table.nodes.route : r if contains(["10.91.2.4/32", "10.91.3.4/32"], r.address_prefix) && r.next_hop_type == "VirtualAppliance"]) == 2 &&
      length([for r in azurerm_firewall_policy_rule_collection_group.egress.network_rule_collection : r if(
        (r.name == "silk-source" && r.action == "Deny" && contains(r.rule[0].destination_addresses, "10.91.2.4")) ||
        (r.name == "silk-clone" && r.action == "Allow" && contains(r.rule[0].destination_addresses, "10.91.3.4"))
      ) && contains(r.rule[0].destination_ports, "1433")]) == 2
    )
    error_message = "Isolated scoring requires its zonal pool and two scoped SQL paths."
  }
}

run "identical_sql_targets" {
  command = plan
  variables {
    silk_placement = { source_sql_ip = "10.91.2.4", clone_sql_ip = "10.91.2.4", zone = "2" }
  }
  expect_failures = [var.silk_placement]
}

run "private_cluster_platform_only" {
  command = plan

  assert {
    condition = (
      azurerm_kubernetes_cluster.private.private_cluster_enabled &&
      length(azurerm_kubernetes_cluster_node_pool.inference) == 0 &&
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

run "isolated_gpu_pool" {
  command = plan
  variables { enable_gpu_inference = true }
  assert {
    condition = (
      one(azurerm_kubernetes_cluster_node_pool.inference).vm_size == "Standard_NC4as_T4_v3" &&
      one(azurerm_kubernetes_cluster_node_pool.inference).mode == "User" &&
      one(azurerm_kubernetes_cluster_node_pool.inference).node_count == 1 &&
      one(azurerm_kubernetes_cluster_node_pool.inference).gpu_driver == "Install" &&
      length(one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule) == 2 &&
      length([for r in one(azurerm_firewall_policy_rule_collection_group.egress.application_rule_collection).rule : r if
        r.name == "gpu-driver-https" && one(r.protocols).type == "Https" && one(r.protocols).port == 443 &&
        one(r.source_addresses) == "10.61.1.0/24" &&
        toset(r.destination_fqdns) == toset(["nvidia.github.io", "us.download.nvidia.com", "download.docker.com"])
      ]) == 1 &&
      one(azurerm_kubernetes_cluster_node_pool.inference).node_labels["accelerator"] == "nvidia-gpu" &&
      one(one(azurerm_kubernetes_cluster_node_pool.inference).node_taints) == "nvidia.com/gpu=true:NoSchedule"
    )
    error_message = "GPU inference requires a dedicated T4 with an installed driver, the inference selector and an exclusive taint."
  }
}
