locals {
  # Naming convention
  resource_suffix = "${var.environment}-${var.location}-${random_string.suffix.result}"

  # Resource names
  resource_group_name          = "rg-stream-analytics-${local.resource_suffix}"
  event_hub_namespace_name     = "evhns-${local.resource_suffix}"
  event_hub_name               = "evh-input-${local.resource_suffix}"
  stream_analytics_job_name    = "asa-job-${local.resource_suffix}"
  sql_server_name              = "sql-${local.resource_suffix}"
  sql_database_name            = "sqldb-analytics-${local.resource_suffix}"
  storage_account_name         = replace("st${local.resource_suffix}", "-", "")
  key_vault_name               = "kv-${local.resource_suffix}"
  log_analytics_workspace_name = "log-${local.resource_suffix}"
  app_insights_name            = "appi-${local.resource_suffix}"

  # Tags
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
  storage_containers = [
    "raw-events",
    "processed-events",
    "archived-events"
  ]

  # SQL Database configuration
  sql_admin_login = "sqladmin"

  # Stream Analytics query
  stream_analytics_query = <<-QUERY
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
}