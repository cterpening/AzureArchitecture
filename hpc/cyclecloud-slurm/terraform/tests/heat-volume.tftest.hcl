mock_provider "azurerm" {}
mock_provider "azapi" {}
variables { admin_password = "Synthetic-Only-VM-P@ssw0rd!" }

run "default_workspace" {
  command = plan
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1 && length(azapi_resource.heat_volume) == 0
    error_message = "The normal scheduler retains monitoring. The separate HPC volume is opt-in."
  }
}

run "monitoring_disabled" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "The monitoring opt-out must remove its workspace."
  }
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
