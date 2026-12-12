mock_provider "azurerm" {}
variables {
  name                 = "raincode-compiler"
  location             = "eastus"
  resource_group_name  = "pilot"
  registry_host        = "pilot.azurecr.io"
  registry_identity_id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/pilot/providers/Microsoft.ManagedIdentity/userAssignedIdentities/puller"
  environment_id       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/pilot/providers/Microsoft.App/managedEnvironments/private"
  licensed_image       = "pilot.azurecr.io/rc-test@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
}
run "manual_licensed_run" {
  command = plan
  assert {
    condition = (one(azurerm_container_app_job.compiler.manual_trigger_config).parallelism == 1 &&
      one(azurerm_container_app_job.compiler.registry).identity == var.registry_identity_id &&
    azurerm_container_app_job.compiler.replica_retry_limit == 0)
    error_message = "Run the entitled compiler only on manual invocation."
  }
}
run "reject_unpinned" {
  command = plan
  variables { licensed_image = "pilot.azurecr.io/test:latest" }
  expect_failures = [azurerm_container_app_job.compiler]
}
