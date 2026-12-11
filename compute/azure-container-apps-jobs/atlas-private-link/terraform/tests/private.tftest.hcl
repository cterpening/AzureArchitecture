mock_provider "azurerm" {}
mock_provider "mongodbatlas" {}
variables {
  settings = {
    project_id = "64b000000000000000000001", cluster_name = "retail-atlas", resource_group = "rg-client",
    subnet_id  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-client/providers/Microsoft.Network/virtualNetworks/client/subnets/endpoint",
    region     = "eastus2", environment = "dev", owner = "retail", cost_center = "cc004"
  }
}
override_resource {
  target          = mongodbatlas_privatelink_endpoint.service
  override_during = plan
  values = {
    private_link_service_name        = "pls_64b000000000000000000002"
    private_link_id                  = "64b000000000000000000002"
    private_link_service_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/atlas/providers/Microsoft.Network/privateLinkServices/pls_64b000000000000000000002"
  }
}
run "private_azure_replica_set" {
  command = plan
  assert {
    condition = (
      mongodbatlas_advanced_cluster.database.replication_specs[0].region_configs[0].provider_name == "AZURE" &&
      mongodbatlas_advanced_cluster.database.replication_specs[0].region_configs[0].region_name == "US_EAST_2" &&
      mongodbatlas_advanced_cluster.database.replication_specs[0].region_configs[0].electable_specs.node_count == 3 &&
      mongodbatlas_advanced_cluster.database.backup_enabled && mongodbatlas_advanced_cluster.database.pit_enabled &&
      mongodbatlas_advanced_cluster.database.termination_protection_enabled &&
      azurerm_private_endpoint.database.subnet_id == var.settings.subnet_id &&
      azurerm_private_endpoint.database.private_service_connection[0].is_manual_connection &&
      azurerm_private_endpoint.database.private_service_connection[0].private_connection_resource_id == mongodbatlas_privatelink_endpoint.service.private_link_service_resource_id &&
      mongodbatlas_privatelink_endpoint_service.binding.private_link_id == mongodbatlas_privatelink_endpoint.service.private_link_id &&
      mongodbatlas_privatelink_endpoint_service.binding.project_id == var.settings.project_id
    )
    error_message = "Provision a protected Azure replica set and bind its Atlas-managed Private Link Service to the selected subnet."
  }
}
run "unreviewed_region_rejected" {
  command = plan
  variables {
    settings = {
      project_id = "64b000000000000000000001", cluster_name = "retail-atlas", resource_group = "rg-client",
      subnet_id  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-client/providers/Microsoft.Network/virtualNetworks/client/subnets/endpoint",
      region     = "unknown", environment = "test", owner = "retail", cost_center = "cc004"
    }
  }
  expect_failures = [var.settings]
}
