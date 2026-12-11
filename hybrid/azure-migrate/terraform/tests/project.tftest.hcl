mock_provider "azurerm" {
  mock_resource "azurerm_storage_account" {
    override_during = plan
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-migrate-dev/providers/Microsoft.Storage/storageAccounts/sttest"
    }
  }
}

run "project_storage_and_tags" {
  command = plan
  variables {
    enable_utility_blob_logs = true
    additional_project_tags  = { Portfolio = "Migration", Environment = "other" }
  }
  assert {
    condition = (
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[0].properties.utilityStorageAccountId == azurerm_storage_account.this.id &&
      azurerm_monitor_diagnostic_setting.utility_blob[0].target_resource_id == "${azurerm_storage_account.this.id}/blobServices/default" &&
      toset([for entry in azurerm_monitor_diagnostic_setting.utility_blob[0].enabled_log : entry.category]) == toset(["StorageRead", "StorageWrite", "StorageDelete"]) &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[0].apiVersion == "2023-01-01" &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[1].scope == "[resourceId('Microsoft.Migrate/migrateProjects', 'migproject-migrate-dev')]" &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[1].properties.tags.Portfolio == "Migration" &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[1].properties.tags.Environment == "dev"
    )
    error_message = "The project must use the utility store and merge additional tags at the migration project scope."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring        = false
    enable_utility_blob_logs = true
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.utility_blob) == 0
    error_message = "The optional monitoring workspace must be absent."
  }
}


run "private_oracle_standby_target" {
  command = plan
  variables {
    oracle_target = jsondecode(file("../oracle/target.example.json"))
  }
  override_data {
    target = data.azurerm_virtual_network.oracle_hub["target"]
    values = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-hub/providers/Microsoft.Network/virtualNetworks/hub" }
  }
  assert {
    condition = (
      azurerm_linux_virtual_machine.oracle["target"].source_image_id == var.oracle_target.imageId &&
      azurerm_linux_virtual_machine.oracle["target"].disable_password_authentication &&
      one(azurerm_network_interface.oracle["target"].ip_configuration).private_ip_address == var.oracle_target.targetAddress &&
      azurerm_virtual_machine_data_disk_attachment.oracle["recovery"].lun == 1 &&
      azurerm_virtual_machine_data_disk_attachment.oracle["data"].lun == 0 &&
      one(azurerm_route_table.oracle["target"].route).next_hop_in_ip_address == var.oracle_target.hubApplianceIp &&
      azurerm_virtual_network_peering.oracle_to_hub["target"].allow_forwarded_traffic &&
      azurerm_virtual_network_peering.hub_to_oracle["target"].allow_forwarded_traffic
    )
    error_message = "The standby needs its private address, routed source network, pinned image and separate data and recovery disks."
  }
}

run "reject_unpinned_oracle_image" {
  command = plan
  variables {
    oracle_target = merge(jsondecode(file("../oracle/target.example.json")), {
      imageId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/gallery/providers/Microsoft.Compute/galleries/approved/images/oracle/versions/latest"
    })
  }
  expect_failures = [var.oracle_target]
}


run "exadata_on_delegated_client_subnet" {
  command = plan
  variables {
    exadata_target = jsondecode(file("../oracle/exadata.example.json"))
  }
  assert {
    condition = (
      jsondecode(azurerm_resource_group_template_deployment.exadata_target[0].template_content).resources[0].type == "Oracle.Database/cloudVmClusters" &&
      jsondecode(azurerm_resource_group_template_deployment.exadata_target[0].parameters_content).cluster.value.subnetId == var.exadata_target.subnetId &&
      jsondecode(azurerm_resource_group_template_deployment.exadata_target[0].parameters_content).cluster.value.licenseModel == "BringYourOwnLicense"
    )
    error_message = "The cluster should bind the supplied client network and explicit licensing choice."
  }
}

run "reject_mismatched_exadata_network" {
  command = plan
  variables {
    exadata_target = merge(jsondecode(file("../oracle/exadata.example.json")), {
      subnetId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ora/providers/Microsoft.Network/virtualNetworks/other/subnets/ora-client"
    })
  }
  expect_failures = [var.exadata_target]
}
