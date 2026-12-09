mock_provider "random" {}
mock_provider "time" {}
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

run "default_workload" {
  command = plan
  assert {
    condition = (
      module.storage_main.resource.body.sku.name == "Standard_GRS" &&
      module.storage_main.resource.body.properties.minimumTlsVersion == "TLS1_2" &&
      module.storage_main.resource.body.properties.allowSharedKeyAccess == false &&
      module.storage_main.resource.body.properties.networkAcls.defaultAction == "Deny" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true

  }
  assert {
    condition = (
      module.storage_main.resource.body.sku.name == "Standard_GRS" &&
      module.storage_main.resource.body.properties.minimumTlsVersion == "TLS1_2" &&
      module.storage_main.resource.body.properties.allowSharedKeyAccess == false &&
      module.storage_main.resource.body.properties.networkAcls.defaultAction == "Deny" &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}
