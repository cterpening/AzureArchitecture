variable "iot_source" {
  description = "Existing IoT Hub in this subscription and its service-read policy. The starter creates a consumer group for this cluster."
  type = object({
    hub_name            = string
    resource_group_name = string
    policy_name         = string
  })
  default = null

  validation {
    condition     = var.iot_source == null ? true : alltrue([for value in values(var.iot_source) : length(trimspace(value)) > 0])
    error_message = "Provide a hub name, resource group and service-read policy name."
  }
}

data "azurerm_client_config" "iot" {
  count = var.iot_source == null ? 0 : 1
}

resource "azurerm_iothub_consumer_group" "telemetry" {
  count                  = var.iot_source == null ? 0 : 1
  name                   = "${azurerm_kusto_cluster.main.name}-telemetry"
  iothub_name            = var.iot_source.hub_name
  resource_group_name    = var.iot_source.resource_group_name
  eventhub_endpoint_name = "events"
}

resource "azurerm_kusto_script" "telemetry" {
  count                      = var.iot_source == null ? 0 : 1
  name                       = "device-telemetry-schema"
  database_id                = azurerm_kusto_database.main.id
  script_content             = file("${path.module}/../iot/telemetry.kql")
  continue_on_errors_enabled = false
}

resource "azurerm_kusto_iothub_data_connection" "telemetry" {
  count                     = var.iot_source == null ? 0 : 1
  name                      = "device-telemetry"
  location                  = azurerm_kusto_database.main.location
  resource_group_name       = azurerm_resource_group.main.name
  cluster_name              = azurerm_kusto_cluster.main.name
  database_name             = azurerm_kusto_database.main.name
  iothub_id                 = "/subscriptions/${data.azurerm_client_config.iot[0].subscription_id}/resourceGroups/${var.iot_source.resource_group_name}/providers/Microsoft.Devices/iotHubs/${var.iot_source.hub_name}"
  consumer_group            = azurerm_iothub_consumer_group.telemetry[0].name
  shared_access_policy_name = var.iot_source.policy_name
  table_name                = "DeviceTelemetry"
  mapping_rule_name         = "DeviceTelemetryJson"
  data_format               = "MULTIJSON"
  database_routing_type     = "Single"

  depends_on = [azurerm_kusto_script.telemetry]
}
