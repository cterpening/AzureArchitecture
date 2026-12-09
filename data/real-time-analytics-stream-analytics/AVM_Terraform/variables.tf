variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner or team responsible for this workload (CAF tag)."
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (CAF tag)."
  type        = string
  default     = "CC-000"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostics, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
variable "allowed_ip_addresses" {
  description = "List of allowed IP addresses for firewall rules"
  type        = list(string)
  default     = []
}

variable "compatibility_level" {
  description = "Compatibility level for Stream Analytics job"
  type        = string
  default     = "1.2"

  validation {
    condition     = contains(["1.0", "1.1", "1.2"], var.compatibility_level)
    error_message = "Compatibility level must be 1.0, 1.1, or 1.2."
  }
}

variable "enable_diagnostics" {
  description = "Enable diagnostic settings"
  type        = bool
  default     = true
}

variable "enable_event_hub_auto_inflate" {
  description = "Enable auto-inflate for Event Hub namespace"
  type        = bool
  default     = true
}

variable "enable_key_vault" {
  description = "Enable Key Vault for secrets management"
  type        = bool
  default     = true
}

variable "enable_power_bi_output" {
  description = "Enable Power BI output for Stream Analytics"
  type        = bool
  default     = false
}

variable "enable_sql_output" {
  description = "Enable SQL Database output for Stream Analytics"
  type        = bool
  default     = true
}

variable "enable_storage_output" {
  description = "Enable Storage output for Stream Analytics"
  type        = bool
  default     = true
}

variable "event_hub_capacity" {
  description = "Throughput units for Event Hub namespace"
  type        = number
  default     = 2

  validation {
    condition     = var.event_hub_capacity >= 1 && var.event_hub_capacity <= 20
    error_message = "Capacity must be between 1 and 20."
  }
}

variable "event_hub_maximum_throughput_units" {
  description = "Maximum throughput units for auto-inflate"
  type        = number
  default     = 10
}

variable "event_hub_partition_count" {
  description = "Number of partitions for Event Hub"
  type        = number
  default     = 4

  validation {
    condition     = var.event_hub_partition_count >= 2 && var.event_hub_partition_count <= 32
    error_message = "Partition count must be between 2 and 32."
  }
}

variable "event_hub_retention_days" {
  description = "Number of days to retain events in Event Hub"
  type        = number
  default     = 7

  validation {
    condition     = var.event_hub_retention_days >= 1 && var.event_hub_retention_days <= 7
    error_message = "Retention days must be between 1 and 7."
  }
}

variable "event_hub_sku" {
  description = "SKU for Event Hub namespace (Basic, Standard)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard"], var.event_hub_sku)
    error_message = "Event Hub SKU must be Basic or Standard."
  }
}

variable "events_late_arrival_max_delay_in_seconds" {
  description = "Maximum delay for late arrival events in seconds"
  type        = number
  default     = 60
}

variable "events_out_of_order_max_delay_in_seconds" {
  description = "Maximum delay for out of order events in seconds"
  type        = number
  default     = 5
}

variable "events_out_of_order_policy" {
  description = "Events out of order policy (Adjust, Drop)"
  type        = string
  default     = "Adjust"

  validation {
    condition     = contains(["Adjust", "Drop"], var.events_out_of_order_policy)
    error_message = "Events out of order policy must be Adjust or Drop."
  }
}

variable "output_error_policy" {
  description = "Output error policy (Stop, Drop)"
  type        = string
  default     = "Drop"

  validation {
    condition     = contains(["Stop", "Drop"], var.output_error_policy)
    error_message = "Output error policy must be Stop or Drop."
  }
}

variable "power_bi_dataset_name" {
  description = "Name of Power BI dataset"
  type        = string
  default     = "RealTimeAnalytics"
}

variable "power_bi_table_name" {
  description = "Name of Power BI table"
  type        = string
  default     = "AggregatedEvents"
}

variable "sql_admin_password" {
  description = "Administrator password for SQL Server"
  type        = string
  sensitive   = true
  default     = null
}

variable "sql_database_max_size_gb" {
  description = "Maximum size of SQL Database in GB"
  type        = number
  default     = 10
}

variable "sql_database_sku" {
  description = "SKU for SQL Database"
  type        = string
  default     = "S1"

  validation {
    condition     = contains(["Basic", "S0", "S1", "S2", "S3", "P1", "P2"], var.sql_database_sku)
    error_message = "SQL Database SKU must be a valid tier."
  }
}

variable "storage_account_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS"], var.storage_account_replication_type)
    error_message = "Replication type must be LRS, GRS, RAGRS, or ZRS."
  }
}

variable "storage_account_tier" {
  description = "Storage account tier (Standard, Premium)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.storage_account_tier)
    error_message = "Storage account tier must be Standard or Premium."
  }
}

variable "streaming_units" {
  description = "Number of streaming units for Stream Analytics job"
  type        = number
  default     = 3

  validation {
    condition     = var.streaming_units >= 1 && var.streaming_units <= 192
    error_message = "Streaming units must be between 1 and 192."
  }
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
