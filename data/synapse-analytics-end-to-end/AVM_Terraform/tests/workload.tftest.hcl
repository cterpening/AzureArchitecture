mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test", location = "eastus2" }
  }

  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {}
mock_provider "time" {}

variables {
  project_name           = "avmtest"
  resource_suffix        = "avm01"
  synapse_admin_password = "Local-Fixture-4!Only"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.synapse_main.name == local.synapse_name
    error_message = "The synapse_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "capture_to_lakehouse" {
  command = plan
  variables {
    cdc_capture = {
      namespace             = "inventory-cdc-sample"
      job_principal_id      = "00000000-0000-0000-0000-000000000001"
      producer_principal_id = "00000000-0000-0000-0000-000000000002"
    }
  }
  assert {
    condition = (
      !azurerm_eventhub_namespace.cdc["inventory"].public_network_access_enabled &&
      !azurerm_eventhub_namespace.cdc["inventory"].local_authentication_enabled &&
      azurerm_role_assignment.cdc_job["cdc-capture"].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.cdc_job["cdc-validated"].role_definition_name == "Storage Blob Data Contributor" &&
      azurerm_role_assignment.cdc_job["cdc-capture"].principal_id == var.cdc_capture.job_principal_id &&
      azurerm_role_assignment.cdc_sender["inventory"].role_definition_name == "Azure Event Hubs Data Sender" &&
      azurerm_role_assignment.cdc_sender["inventory"].principal_id == var.cdc_capture.producer_principal_id &&
      azurerm_role_assignment.capture_writer["inventory"].role_definition_name == "Storage Blob Data Contributor"
    )
    error_message = "Keep default ingress private and grant the source, job and producer their respective data roles."
  }
  assert {
    condition = (
      azapi_resource.inventory["inventory"].body.properties.captureDescription.destination.identity.type == "SystemAssigned" &&
      azapi_resource.inventory["inventory"].body.properties.captureDescription.destination.properties.blobContainer == "cdc-capture" &&
      azapi_resource.inventory["inventory"].body.properties.captureDescription.encoding == "Avro"
    )
    error_message = "Persist inventoried changes using Avro capture with the namespace identity."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.synapse_main.name == local.synapse_name
    error_message = "The synapse_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
