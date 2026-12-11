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
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = length(azurerm_postgresql_flexible_server_database.sensor) == 0
    error_message = "Sensor data storage is opt-in."
  }
  assert {
    condition     = azurerm_eventhub.input.partition_count == var.event_hub_partition_count && azurerm_eventhub.input.message_retention == var.event_hub_retention_days
    error_message = "The workload event hub must retain its original partition count and retention window."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    sensor_services = {
      resource_group        = "rg-sensor"
      cosmos_account        = "cos-sensor-demo"
      postgres_server       = "pg-sensor-demo"
      workload_principal_id = "00000000-0000-0000-0000-000000000017"
    }
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  override_data {
    target          = data.azurerm_cosmosdb_account.sensor[0]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-sensor/providers/Microsoft.DocumentDB/databaseAccounts/cos-sensor-demo" }
  }
  override_data {
    target          = data.azurerm_postgresql_flexible_server.sensor[0]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-sensor/providers/Microsoft.DBforPostgreSQL/flexibleServers/pg-sensor-demo" }
  }
  assert {
    condition = (azurerm_cosmosdb_sql_container.readings[0].partition_key_paths[0] == "/sensorId" &&
      azurerm_cosmosdb_sql_role_assignment.sensor_writer[0].principal_id == var.sensor_services.workload_principal_id &&
      endswith(azurerm_cosmosdb_sql_role_assignment.sensor_writer[0].scope, "/dbs/sensorstream/colls/readings") &&
    azurerm_postgresql_flexible_server_database.sensor[0].name == "sensorstream")
    error_message = "Route immutable sensor readings and checkpoints to their dedicated data stores."
  }
  assert {
    condition     = azurerm_eventhub.input.partition_count == var.event_hub_partition_count && azurerm_eventhub.input.message_retention == var.event_hub_retention_days
    error_message = "The workload event hub must retain its original partition count and retention window."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
