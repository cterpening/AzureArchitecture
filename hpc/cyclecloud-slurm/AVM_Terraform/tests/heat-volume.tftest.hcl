mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults        = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}
mock_provider "time" {}
mock_provider "tls" {}

variables {
  admin_password = "Synthetic-Only-VM-P@ssw0rd!"
}

run "bounded_shared_storage" {
  command = plan
  variables {
    heat_volume = {
      pool_id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/storage/providers/Microsoft.NetApp/netAppAccounts/engineering/capacityPools/standard"
      delegated_subnet  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fabric/providers/Microsoft.Network/virtualNetworks/research/subnets/anf"
      bootstrap_address = "10.2.2.11"
      worker_cidr       = "10.2.3.0/24"
      service_level     = "Standard"
      volume_name       = "heat-results"
    }
  }
  assert {
    condition = (
      azapi_resource.heat_volume[0].parent_id == var.heat_volume.pool_id &&
      azapi_resource.heat_volume[0].body.properties.subnetId == var.heat_volume.delegated_subnet &&
      azapi_resource.heat_volume[0].body.properties.usageThreshold == 107374182400 &&
      one(azapi_resource.heat_volume[0].body.properties.protocolTypes) == "NFSv4.1" &&
      azapi_resource.heat_volume[0].body.properties.exportPolicy.rules[0].hasRootAccess &&
      azapi_resource.heat_volume[0].body.properties.exportPolicy.rules[0].allowedClients == var.heat_volume.bootstrap_address &&
      !azapi_resource.heat_volume[0].body.properties.exportPolicy.rules[1].hasRootAccess &&
      azapi_resource.heat_volume[0].body.properties.exportPolicy.rules[1].allowedClients == var.heat_volume.worker_cidr
    )
    error_message = "Verify the NFS results volume and scope the two distinct export privileges."
  }
}
