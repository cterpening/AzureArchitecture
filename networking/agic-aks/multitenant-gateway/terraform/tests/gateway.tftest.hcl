mock_provider "azurerm" {
  mock_resource "azurerm_kubernetes_cluster" {
    override_during = plan
    defaults = {
      id                     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-tenant-gateway/providers/Microsoft.ContainerService/managedClusters/aks-tenant-gateway"
      oidc_issuer_url        = "https://eastus2.oic.prod-aks.azure.com/test/issuer/"
      node_resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-tenant-gateway-nodes"
    }
  }
}
variables { admin_group_id = "00000000-0000-0000-0000-000000000099" }
run "private_cluster_and_workload_identity" {
  command = plan
  assert {
    condition = (
      azurerm_kubernetes_cluster.main.private_cluster_enabled && !azurerm_kubernetes_cluster.main.private_cluster_public_fqdn_enabled &&
      azurerm_kubernetes_cluster.main.local_account_disabled && one(azurerm_kubernetes_cluster.main.azure_active_directory_role_based_access_control).admin_group_object_ids == tolist([var.admin_group_id]) &&
      azurerm_kubernetes_cluster.main.workload_identity_enabled && azurerm_kubernetes_cluster.main.oidc_issuer_enabled &&
      azurerm_federated_identity_credential.controller.subject == "system:serviceaccount:azure-alb-system:alb-controller-sa" &&
      azurerm_federated_identity_credential.controller.issuer == azurerm_kubernetes_cluster.main.oidc_issuer_url &&
      toset(azurerm_federated_identity_credential.controller.audience) == toset(["api://AzureADTokenExchange"]) &&
      azurerm_role_assignment.controller["manager"].role_definition_name == "AppGw for Containers Configuration Manager" &&
      azurerm_role_assignment.controller["nodes"].role_definition_name == "Reader" &&
      azurerm_role_assignment.controller["nodes"].scope == azurerm_kubernetes_cluster.main.node_resource_group_id &&
      azurerm_role_assignment.controller["subnet"].role_definition_name == "Network Contributor"
    )
    error_message = "Keep the private cluster, platform administrator group and ALB workload identity trust and scopes."
  }
}
run "dedicated_frontend_and_waf" {
  command = plan
  assert {
    condition = (
      one(azurerm_subnet.gateway.address_prefixes) == "10.85.2.0/24" &&
      one(one(azurerm_subnet.gateway.delegation).service_delegation).name == "Microsoft.ServiceNetworking/trafficControllers" &&
      one(azurerm_kubernetes_cluster.main.network_profile).network_plugin == "azure" && one(azurerm_kubernetes_cluster.main.network_profile).network_policy == "calico" &&
      azurerm_application_load_balancer_frontend.public.name == "public" && azurerm_application_load_balancer_subnet_association.gateway.name == "gateway" &&
      one(azurerm_web_application_firewall_policy.main.policy_settings).mode == "Prevention" &&
      one(one(azurerm_web_application_firewall_policy.main.managed_rules).managed_rule_set).version == "2.1" &&
      azurerm_application_load_balancer_security_policy.main.name == "waf" &&
      length(azurerm_monitor_diagnostic_setting.services) == 2
    )
    error_message = "Tenants require a shared ALB frontend, dedicated /24 association, DRS 2.1 WAF and service diagnostics."
  }
}
run "reject_invalid_platform_group" {
  command = plan
  variables { admin_group_id = "unconfigured" }
  expect_failures = [var.admin_group_id]
}
