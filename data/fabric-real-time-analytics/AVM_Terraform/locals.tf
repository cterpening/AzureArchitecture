locals {
  fabric_name        = replace(lower("fabric${var.workload}${var.environment}"), "-", "")
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-fabric-real-time-analytics-${var.environment}"
  log_analytics_name  = "log-fabric-real-time-analytics-${var.environment}"
  identity_name       = "id-fabric-real-time-analytics-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
}
