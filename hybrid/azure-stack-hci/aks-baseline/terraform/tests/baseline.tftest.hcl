mock_provider "azurerm" {}
mock_provider "azapi" {}
variables {
  location              = "eastus"
  site                  = { custom_location_id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/hci/providers/Microsoft.ExtendedLocation/customLocations/edge", logical_network_id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/hci/providers/Microsoft.AzureStackHCI/logicalNetworks/edge", subnet = "192.168.70.0/24" }
  kubernetes_version    = "v1.32.4"
  admin_group_object_id = "00000000-0000-4000-8000-000000000011"
  runtime_principal_id  = "00000000-0000-4000-8000-000000000012"
  ssh_public_key        = trimspace(file("../../../../scripts/fixtures/terraform-test.pub"))
  git_source            = { url = "https://example.test/git/edge", commit = "1111111111111111111111111111111111111111", path = "./hybrid/azure-stack-hci/aks-baseline/workload" }
}
run "physical_cluster_and_cloud_operations" {
  command = plan
  assert {
    condition     = azapi_resource.cluster.body.kind == "ProvisionedCluster" && azapi_resource.cluster.body.properties.aadProfile.enableAzureRBAC && one(azapi_resource.cluster.identity).type == "SystemAssigned" && azapi_resource.provisioned.body.extendedLocation.name == var.site.custom_location_id && azapi_resource.provisioned.body.properties.controlPlane.count == 3 && azapi_resource.provisioned.body.properties.agentPoolProfiles[0].count == 3 && azapi_resource.provisioned.body.properties.cloudProviderProfile.infraNetworkProfile.vnetSubnetIds == [var.site.logical_network_id]
    error_message = "Use the registered local fabric with a real quorum, workers and Entra authorization."
  }
  assert {
    condition     = azapi_resource.provisioned.body.properties.networkProfile.networkPolicy == "calico" && azapi_resource.provisioned.body.properties.controlPlane.controlPlaneEndpoint.hostIP == "192.168.70.8" && azapi_resource.addresses.body.properties.addresses == ["192.168.70.193-192.168.70.222"] && azapi_resource.addresses.body.properties.advertiseMode == "ARP" && azurerm_arc_kubernetes_cluster_extension.addons["arcnetworking"].configuration_settings["k8sRuntimeFpaObjectId"] == var.runtime_principal_id
    error_message = "Keep the control-plane VIP, service range and managed MetalLB runtime separate."
  }
  assert {
    condition     = length(azurerm_arc_kubernetes_cluster_extension.addons) == 4 && azurerm_kubernetes_flux_configuration.baseline.git_repository[0].reference_value == var.git_source.commit && one(azurerm_kubernetes_flux_configuration.baseline.kustomizations).wait && length(azurerm_role_assignment.operators) == 2 && toset([for log in azurerm_monitor_diagnostic_setting.cluster.enabled_log : log.category]) == toset(["kube-apiserver", "kube-audit-admin"])
    error_message = "Require the pinned workload source, runtime extensions and scoped administration and logs."
  }
}
run "five_control_planes" {
  command = plan
  variables { control_planes = 5 }
  assert {
    condition     = azapi_resource.provisioned.body.properties.controlPlane.count == 5
    error_message = "Support a five-member physical control plane."
  }
}
run "reject_even_quorum" {
  command = plan
  variables { control_planes = 2 }
  expect_failures = [var.control_planes]
}
run "reject_overlapping_lan" {
  command = plan
  variables { site = { custom_location_id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/hci/providers/Microsoft.ExtendedLocation/customLocations/edge", logical_network_id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/hci/providers/Microsoft.AzureStackHCI/logicalNetworks/edge", subnet = "10.244.0.0/24" } }
  expect_failures = [var.site]
}
run "reject_mutable_ref" {
  command = plan
  variables { git_source = { url = "https://example.test/git/edge", commit = "main", path = "./workload" } }
  expect_failures = [var.git_source]
}
