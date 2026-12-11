mock_provider "azurerm" {}
mock_provider "random" {}

variables { project_name = "factory" }

run "baseline" {
  command = plan
  assert {
    condition     = length(azurerm_storage_container.measurements) == 0 && length(azurerm_role_assignment.edge_sender) == 0
    error_message = "The optional gateway must not grant access by default."
  }
}

run "industrial_measurements" {
  command = plan
  variables {
    edge_telemetry = {
      publisher_id = "00000000-0000-0000-0000-000000000001"
      archiver_id  = "00000000-0000-0000-0000-000000000002"
      cloud_archiver = {
        environment_id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/factory/providers/Microsoft.App/managedEnvironments/operations"
        identity_id    = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/factory/providers/Microsoft.ManagedIdentity/userAssignedIdentities/archiver"
        client_id      = "00000000-0000-0000-0000-000000000004"
        registry       = "factory.azurecr.io"
        image          = "factory.azurecr.io/opc-archive@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      }
    }
  }
  assert {
    condition = (
      azurerm_storage_container.measurements[0].container_access_type == "private" &&
      azurerm_role_assignment.edge_sender[0].principal_id == var.edge_telemetry.publisher_id &&
      azurerm_role_assignment.edge_receiver[0].principal_id == var.edge_telemetry.archiver_id &&
      azurerm_role_assignment.measurement_writer[0].principal_id == var.edge_telemetry.archiver_id &&
      azurerm_eventhub.iot_events.partition_count == 4 &&
      azurerm_container_app.archiver[0].template[0].min_replicas == 1 && length(azurerm_container_app.archiver[0].ingress) == 0
    )
    error_message = "The gateway and cloud archiver require separate data roles and a private archive."
  }
}
