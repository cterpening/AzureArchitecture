locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-real-time-analytics-stream-analytics-${var.environment}"
  log_analytics_name  = "log-real-time-analytics-stream-analytics-${var.environment}"
  identity_name       = "id-real-time-analytics-stream-analytics-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "real-time-analytics-stream-analytics"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
locals {
  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = "RealTimeAnalytics"
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Engineering"
      DataClassification = "Confidential"
      Solution           = "Real-time Analytics"
    },
    var.tags
  )

  # Event Hub configuration
  event_hub_consumer_group = "stream-analytics-consumer"

  # Storage containers
  event_hub_name           = "evh-input-${local.resource_suffix}"
  event_hub_namespace_name = "evhns-${local.resource_suffix}"
  key_vault_name           = "kv-${local.resource_suffix}"
  sql_admin_login          = "sqladmin"

  # Stream Analytics query
  sql_database_name         = "sqldb-analytics-${local.resource_suffix}"
  sql_server_name           = "sql-${local.resource_suffix}"
  storage_account_name      = replace("st${local.resource_suffix}", "-", "")
  stream_analytics_job_name = "asa-job-${local.resource_suffix}"
  stream_analytics_query    = <<-QUERY
    -- Input from Event Hub
    WITH FilteredEvents AS (
        SELECT
            EventId,
            EventType,
            DeviceId,
            Value,
            CAST(Timestamp AS datetime) AS EventTime,
            Location
        FROM
            [input-eventhub] TIMESTAMP BY Timestamp
        WHERE
            EventType IS NOT NULL
            AND Value IS NOT NULL
            AND DeviceId IS NOT NULL
    )

    -- Aggregate with tumbling window (5 minutes)
    SELECT
        EventType,
        COUNT(*) AS EventCount,
        AVG(Value) AS AvgValue,
        MIN(Value) AS MinValue,
        MAX(Value) AS MaxValue,
        System.Timestamp() AS WindowEnd
    INTO
        [output-sql]
    FROM
        FilteredEvents
    GROUP BY
        EventType,
        TumblingWindow(minute, 5)

    -- Raw events to storage
    SELECT
        *
    INTO
        [output-storage]
    FROM
        FilteredEvents
  QUERY
  resource_suffix           = "${var.environment}-${var.location}-${random_string.suffix.result}"

  # Resource names
}

locals {
  app_insights_name = "appi-${local.resource_suffix}"
}
