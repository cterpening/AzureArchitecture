# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

module "namespace_main" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = "evhns-${var.project_name}-${local.resource_suffix}"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  sku                           = "Standard"
  capacity                      = 1
  tags                          = local.common_tags
  local_authentication_enabled  = true
  public_network_access_enabled = true
  enable_telemetry              = var.enable_avm_telemetry
}

resource "azurerm_eventhub" "input" {
  name                = "asa-input"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 4
  message_retention   = 1
}

resource "azurerm_eventhub_consumer_group" "asa" {
  name                = "asa-consumer"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  eventhub_name       = azurerm_eventhub.input.name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_eventhub_authorization_rule" "asa_listen" {
  name                = "asa-listen"
  namespace_name      = nonsensitive(module.namespace_main.resource.name)
  eventhub_name       = azurerm_eventhub.input.name
  resource_group_name = azurerm_resource_group.main.name
  listen              = true
  send                = false
  manage              = false
}

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_container" "output" {
  name                  = "asa-output"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_stream_analytics_job" "main" {
  name                                     = "asa-${var.project_name}-${local.resource_suffix}"
  resource_group_name                      = azurerm_resource_group.main.name
  location                                 = azurerm_resource_group.main.location
  compatibility_level                      = "1.2"
  data_locale                              = "en-US"
  events_late_arrival_max_delay_in_seconds = 60
  events_out_of_order_max_delay_in_seconds = 50
  events_out_of_order_policy               = "Adjust"
  output_error_policy                      = "Drop"
  streaming_units                          = var.streaming_units
  tags                                     = local.common_tags

  transformation_query = <<-QUERY
    SELECT
      System.Timestamp() AS WindowEnd,
      deviceId,
      COUNT(*) AS EventCount,
      AVG(CAST(temperature AS FLOAT)) AS AvgTemperature,
      MAX(CAST(temperature AS FLOAT)) AS MaxTemperature
    INTO [BlobOutput]
    FROM [EventHubInput] TIMESTAMP BY EventEnqueuedUtcTime
    GROUP BY
      deviceId,
      TumblingWindow(second, 30)
  QUERY

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_stream_analytics_stream_input_eventhub" "main" {
  name                         = "EventHubInput"
  stream_analytics_job_name    = azurerm_stream_analytics_job.main.name
  resource_group_name          = azurerm_resource_group.main.name
  eventhub_consumer_group_name = azurerm_eventhub_consumer_group.asa.name
  eventhub_name                = azurerm_eventhub.input.name
  servicebus_namespace         = nonsensitive(module.namespace_main.resource.name)
  shared_access_policy_key     = azurerm_eventhub_authorization_rule.asa_listen.primary_key
  shared_access_policy_name    = azurerm_eventhub_authorization_rule.asa_listen.name

  serialization {
    type     = "Json"
    encoding = "UTF8"
  }
}

resource "azurerm_stream_analytics_output_blob" "main" {
  name                      = "BlobOutput"
  stream_analytics_job_name = azurerm_stream_analytics_job.main.name
  resource_group_name       = azurerm_resource_group.main.name
  storage_account_name      = azurerm_storage_account.main.name
  storage_account_key       = azurerm_storage_account.main.primary_access_key
  storage_container_name    = azurerm_storage_container.output.name
  path_pattern              = "output/{date}/{time}"
  date_format               = "yyyy-MM-dd"
  time_format               = "HH"

  serialization {
    type     = "Json"
    encoding = "UTF8"
    format   = "LineSeparated"
  }
}
