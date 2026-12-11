mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}

run "standalone_cluster" {
  command = plan

  assert {
    condition = (
      length(azurerm_iothub_consumer_group.telemetry) == 0 &&
      length(azurerm_kusto_script.telemetry) == 0 &&
      length(azurerm_kusto_iothub_data_connection.telemetry) == 0 &&
      one(azurerm_log_analytics_workspace.main).sku == "PerGB2018"
    )
    error_message = "The standalone cluster must retain monitoring and require no IoT resources."
  }
}

run "device_telemetry" {
  command = plan

  variables {
    iot_source = {
      hub_name            = "plant-telemetry"
      resource_group_name = "rg-devices"
      policy_name         = "adx-service-read"
    }
    enable_monitoring = false
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      one(azurerm_iothub_consumer_group.telemetry).eventhub_endpoint_name == "events" &&
      one(azurerm_iothub_consumer_group.telemetry).resource_group_name == "rg-devices" &&
      one(azurerm_iothub_consumer_group.telemetry).iothub_name == "plant-telemetry" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).iothub_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-devices/providers/Microsoft.Devices/iotHubs/plant-telemetry" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).consumer_group == "adxdev-telemetry" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).shared_access_policy_name == "adx-service-read" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).database_name == "telemetry-db" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).database_routing_type == "Single" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).data_format == "MULTIJSON" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).table_name == "DeviceTelemetry" &&
      one(azurerm_kusto_iothub_data_connection.telemetry).mapping_rule_name == "DeviceTelemetryJson" &&
      !one(azurerm_kusto_script.telemetry).continue_on_errors_enabled
    )
    error_message = "The events consumer group, read policy, schema and connector must bind the selected hub to the telemetry table."
  }
}
