mock_provider "azurerm" {}
variables { admin_group_id = "00000000-0000-0000-0000-000000000099" }
run "private_cluster_and_service_networks" {
  command = plan
  assert {
    condition = (
      azurerm_kubernetes_cluster.main.private_cluster_enabled && !azurerm_kubernetes_cluster.main.private_cluster_public_fqdn_enabled &&
      one(azurerm_kubernetes_cluster.main.api_server_access_profile).virtual_network_integration_enabled && azurerm_kubernetes_cluster.main.local_account_disabled &&
      one(one(azurerm_subnet.api.delegation).service_delegation).name == "Microsoft.ContainerService/managedClusters" &&
      one(azurerm_subnet.main["ingress"].address_prefixes) == "10.77.2.0/24" &&
      one(azurerm_subnet.main["privatelink"].address_prefixes) == "10.77.3.0/24" && !azurerm_subnet.main["privatelink"].private_link_service_network_policies_enabled &&
      one(azurerm_kubernetes_cluster.main.network_profile).outbound_type == "userAssignedNATGateway" &&
      toset(keys(azurerm_subnet_nat_gateway_association.nodes)) == toset(["system", "apps"]) &&
      azurerm_kubernetes_cluster_node_pool.apps.mode == "User" && azurerm_kubernetes_cluster_node_pool.apps.node_count == 2 &&
      output.pls_name == "pls-private-origin"
    )
    error_message = "Keep the private integrated AKS API, dedicated PLS NAT and ingress ranges, and node NAT egress."
  }
}
run "reject_unknown_admin_group" {
  command = plan
  variables { admin_group_id = "missing" }
  expect_failures = [var.admin_group_id]
}
