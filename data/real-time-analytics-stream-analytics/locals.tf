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