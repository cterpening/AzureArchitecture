locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-stream-analytics-${var.environment}"
  log_analytics_name  = "log-stream-analytics-${var.environment}"
  identity_name       = "id-stream-analytics-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "streamanalytics"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}