# Stream Analytics Job
resource "azurerm_stream_analytics_job" "main" {
  name                                     = local.stream_analytics_job_name
  resource_group_name                      = azurerm_resource_group.main.name
  location                                 = azurerm_resource_group.main.location
  compatibility_level                      = var.compatibility_level
  data_locale                              = "en-US"
  events_late_arrival_max_delay_in_seconds = var.events_late_arrival_max_delay_in_seconds
  events_out_of_order_max_delay_in_seconds = var.events_out_of_order_max_delay_in_seconds
  events_out_of_order_policy               = var.events_out_of_order_policy
  output_error_policy                      = var.output_error_policy
  streaming_units                          = var.streaming_units
  transformation_query                     = local.stream_analytics_query

  tags = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# Stream Analytics Input - Event Hub
resource "azurerm_stream_analytics_stream_input_eventhub" "main" {
  name                         = "input-eventhub"
  stream_analytics_job_name    = azurerm_stream_analytics_job.main.name
  resource_group_name          = azurerm_resource_group.main.name
  eventhub_consumer_group_name = azurerm_eventhub_consumer_group.stream_analytics.name
  eventhub_name                = azurerm_eventhub.input.name
  servicebus_namespace         = nonsensitive(module.namespace_main.resource.name)
  shared_access_policy_key     = azurerm_eventhub_authorization_rule.stream_analytics.primary_key
  shared_access_policy_name    = azurerm_eventhub_authorization_rule.stream_analytics.name

  serialization {
    type     = "Json"
    encoding = "UTF8"
  }
}

# Stream Analytics Output - SQL Database
resource "azurerm_stream_analytics_output_mssql" "main" {
  count = var.enable_sql_output ? 1 : 0

  name                      = "output-sql"
  stream_analytics_job_name = azurerm_stream_analytics_job.main.name
  resource_group_name       = azurerm_resource_group.main.name
  server                    = azurerm_mssql_server.main[0].fully_qualified_domain_name
  database                  = azurerm_mssql_database.main[0].name
  table                     = "AggregatedEvents"
  user                      = local.sql_admin_login
  password                  = azurerm_mssql_server.main[0].administrator_login_password
}

# Stream Analytics Output - Blob Storage
resource "azurerm_stream_analytics_output_blob" "main" {
  count = var.enable_storage_output ? 1 : 0

  name                      = "output-storage"
  stream_analytics_job_name = azurerm_stream_analytics_job.main.name
  resource_group_name       = azurerm_resource_group.main.name
  storage_account_name      = azurerm_storage_account.main.name
  storage_account_key       = azurerm_storage_account.main.primary_access_key
  storage_container_name    = azurerm_storage_container.processed[0].name
  path_pattern              = "events/{date}/{time}"
  date_format               = "yyyy-MM-dd"
  time_format               = "HH"

  serialization {
    type     = "Json"
    encoding = "UTF8"
    format   = "LineSeparated"
  }
}

# Stream Analytics Output - Power BI (requires manual configuration)
# Note: Power BI output must be configured manually in Azure Portal
# Uncomment and configure after deployment if needed
# resource "azurerm_stream_analytics_output_powerbi" "main" {
#   count = var.enable_power_bi_output ? 1 : 0
#
#   name                     = "output-powerbi"
#   stream_analytics_job_id  = azurerm_stream_analytics_job.main.id
#   dataset                  = var.power_bi_dataset_name
#   table                    = var.power_bi_table_name
#   group_id                 = "00000000-0000-0000-0000-000000000000" # Replace with your Power BI group ID
#   group_name               = "My Workspace" # Replace with your Power BI workspace name
# }

# Diagnostic Settings for Stream Analytics Job
resource "azurerm_monitor_diagnostic_setting" "stream_analytics" {
  count = (var.enable_monitoring && var.enable_diagnostics) ? 1 : 0

  name                       = "stream-analytics-diagnostics"
  target_resource_id         = azurerm_stream_analytics_job.main.id
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.main[*].id)

  enabled_log {
    category = "Execution"
  }

  enabled_log {
    category = "Authoring"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
