# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_stream_analytics_job" "main" {
  name                                     = "asa-${local.environment}"
  resource_group_name                      = azurerm_resource_group.main.name
  location                                 = azurerm_resource_group.main.location
  compatibility_level                      = "1.2"
  data_locale                              = "en-US"
  events_out_of_order_policy               = "Adjust"
  output_error_policy                      = "Stop"
  events_out_of_order_max_delay_in_seconds = 50
  streaming_units                          = 3
  tags                                     = local.tags

  transformation_query = <<-QUERY
    SELECT *
    INTO [output]
    FROM [input]
  QUERY
}