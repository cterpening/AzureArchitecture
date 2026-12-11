mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {}

variables {
  project_name           = "sparkcheck"
  synapse_admin_password = "Local-Fixture-4!Only"
  resource_suffix        = "audit"
}

run "spark_default" {
  command = plan
  assert {
    condition     = azurerm_synapse_spark_pool.main.spark_version == "3.5"
    error_message = "Workloads require supported Spark 3.5."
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
      one(one(azurerm_eventhub.inventory["inventory"].capture_description).destination).storage_authentication_type == "SystemAssigned" &&
      one(one(azurerm_eventhub.inventory["inventory"].capture_description).destination).blob_container_name == "cdc-capture" &&
      one(azurerm_eventhub.inventory["inventory"].capture_description).encoding == "Avro"
    )
    error_message = "Persist inventoried changes using Avro capture with the namespace identity."
  }
}

run "spark_without_diagnostics" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = azurerm_synapse_spark_pool.main.spark_version == "3.5"
    error_message = "Workloads require supported Spark 3.5."
  }
}
