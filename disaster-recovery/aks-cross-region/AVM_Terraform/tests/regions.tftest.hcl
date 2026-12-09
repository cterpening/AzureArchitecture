mock_provider "time" {}
mock_provider "random" {}
mock_provider "azurerm" {}
mock_provider "azapi" {}

run "default_regions_and_roles" {
  command = plan

  assert {
    condition = (
      azurerm_resource_group.primary.name == "rg-aks-cross-region-dev" &&
      azurerm_resource_group.secondary.name == "rg-aks-cross-region-secondary-dev" &&
      azurerm_resource_group.primary.location != azurerm_resource_group.secondary.location &&
      azurerm_kubernetes_cluster.primary.resource_group_name == azurerm_resource_group.primary.name &&
      azurerm_kubernetes_cluster.secondary.resource_group_name == azurerm_resource_group.secondary.name &&
      toset(keys(azurerm_role_assignment.kubelet_pull)) == toset(["primary", "secondary"]) &&
      length(azurerm_traffic_manager_external_endpoint.ingress) == 0 &&
      length(azurerm_private_dns_cname_record.release) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "Expect two distinct regional groups and cluster identities, without empty ingress targets."
  }
}

run "regional_overrides_and_real_ingress" {
  command = plan

  variables {
    environment                   = "prod"
    secondary_resource_group_name = "rg-west-existing"
    location                      = "eastus"
    location_secondary            = "centralus"
    enable_monitoring             = false
    ingress_targets               = { primary = "east.example.org", secondary = "central.example.org" }
  }

  assert {
    condition = (
      azurerm_resource_group.primary.name == "rg-aks-cross-region-prod" &&
      azurerm_resource_group.secondary.name == "rg-west-existing" &&
      azurerm_kubernetes_cluster.primary.location == "eastus" &&
      azurerm_kubernetes_cluster.secondary.location == "centralus" &&
      azurerm_traffic_manager_external_endpoint.ingress["primary"].target == "east.example.org" &&
      azurerm_traffic_manager_external_endpoint.ingress["primary"].priority == 1 &&
      azurerm_traffic_manager_external_endpoint.ingress["secondary"].target == "central.example.org" &&
      azurerm_traffic_manager_external_endpoint.ingress["secondary"].priority == 2 &&
      length(azurerm_role_assignment.kubelet_pull) == 2 &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "Preserve the explicit secondary group, regional targets and priorities through monitoring opt-out."
  }
}

run "reject_colliding_group_names" {
  command = plan

  variables { secondary_resource_group_name = "RG-AKS-CROSS-REGION-DEV" }
  expect_failures = [azurerm_resource_group.secondary]
}

run "reject_duplicate_locations" {
  command = plan

  variables { location_secondary = "eastus2" }
  expect_failures = [azurerm_resource_group.secondary]
}
