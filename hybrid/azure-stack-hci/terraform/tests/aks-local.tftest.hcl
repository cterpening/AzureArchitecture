mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000002", client_id = "00000000-0000-0000-0000-000000000003"
      object_id = "00000000-0000-0000-0000-000000000004", subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azapi" {}
mock_provider "random" {}

override_resource {
  target          = azurerm_arc_kubernetes_provisioned_cluster.edge[0]
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/site/providers/Microsoft.Kubernetes/connectedClusters/east-workloads" }
}

variables {
  project_name    = "hci"
  resource_suffix = "fixture"
  aks_local = {
    cluster_name       = "east-workloads", custom_location_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/site/providers/Microsoft.ExtendedLocation/customLocations/east"
    logical_network_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/site/providers/Microsoft.AzureStackHCI/logicalNetworks/aks"
    control_plane_ip   = "10.42.0.70", kubernetes_version = "1.34.4", vm_size = "Standard_A4_v2"
    ssh_public_key     = "ssh-rsa fixture", admin_group_id = "00000000-0000-0000-0000-000000000005"
    repository         = "https://git.example/edge.git", branch = "main", path = "./release", git_secret = "site-git"
  }
}

run "opt_in" {
  command = plan
  variables { aks_local = null }
  assert {
    condition     = length(azurerm_arc_kubernetes_provisioned_cluster.edge) == 0 && length(azapi_resource.edge_instance) == 0 && length(azurerm_arc_kubernetes_flux_configuration.delivery) == 0
    error_message = "Leave Azure Local workload provisioning disabled by default."
  }
}
run "local_cluster_and_flux" {
  command = plan
  assert {
    condition = (
      azapi_resource.edge_instance[0].type == "Microsoft.HybridContainerService/provisionedClusterInstances@2024-01-01" &&
      azapi_resource.edge_instance[0].parent_id == azurerm_arc_kubernetes_provisioned_cluster.edge[0].id &&
      azapi_resource.edge_instance[0].body.extendedLocation.name == var.aks_local.custom_location_id &&
      azapi_resource.edge_instance[0].body.properties.cloudProviderProfile.infraNetworkProfile.vnetSubnetIds[0] == var.aks_local.logical_network_id &&
      azapi_resource.edge_instance[0].body.properties.controlPlane.count == 3 &&
      azapi_resource.edge_instance[0].body.properties.agentPoolProfiles[0].count == 2 &&
      azapi_resource.edge_instance[0].body.properties.agentPoolProfiles[0].nodeLabels.workload == "edge" &&
      azapi_resource.edge_instance[0].body.properties.controlPlane.controlPlaneEndpoint.hostIP == var.aks_local.control_plane_ip &&
      azurerm_arc_kubernetes_cluster_extension.delivery[0].cluster_id == azapi_resource.edge_instance[0].parent_id &&
      azurerm_arc_kubernetes_flux_configuration.delivery[0].scope == "namespace" &&
      one(azurerm_arc_kubernetes_flux_configuration.delivery[0].git_repository).local_auth_reference == "site-git" &&
      one(azurerm_arc_kubernetes_flux_configuration.delivery[0].kustomizations).path == "./release"
    )
    error_message = "Create the Arc instance on Azure Local, and reconcile its namespaced release from the protected repository."
  }
}
run "reject_public_virtual_network" {
  command = plan
  variables { aks_local = merge(var.aks_local, { logical_network_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/site/providers/Microsoft.Network/virtualNetworks/cloud" }) }
  expect_failures = [var.aks_local]
}
run "reject_unpinned_kubernetes" {
  command = plan
  variables { aks_local = merge(var.aks_local, { kubernetes_version = "latest" }) }
  expect_failures = [var.aks_local]
}

run "foundation_monitoring_off" {
  command = plan
  variables {
    aks_local         = null
    enable_monitoring = false
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Honor the existing Azure Local foundation monitoring switch."
  }
}
