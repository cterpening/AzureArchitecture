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
  project_name   = "avmtest"
  admin_password = "Synthetic-Only-VM-P@ssw0rd!"
  ssh_public_key = file("../../../scripts/fixtures/terraform-test.pub")
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      module.vm_confidential.resource.body.properties.hardwareProfile.vmSize == "Standard_DC4s_v3" &&
      module.vm_confidential.resource.body.properties.storageProfile.imageReference.sku == "22_04-lts-cvm" &&
      module.vm_confidential.resource.body.properties.storageProfile.osDisk.managedDisk.storageAccountType == "Premium_LRS" &&
      module.vm_confidential.resource.body.properties.securityProfile.uefiSettings.vTpmEnabled &&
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
      module.vm_confidential.resource.body.properties.hardwareProfile.vmSize == "Standard_DC4s_v3" &&
      module.vm_confidential.resource.body.properties.storageProfile.imageReference.sku == "22_04-lts-cvm" &&
      module.vm_confidential.resource.body.properties.storageProfile.osDisk.managedDisk.storageAccountType == "Premium_LRS" &&
      module.vm_confidential.resource.body.properties.securityProfile.uefiSettings.vTpmEnabled &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}
