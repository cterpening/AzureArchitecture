locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-arc-enabled-sql-${var.environment}"
  log_analytics_name  = "log-arc-enabled-sql-${var.environment}"
  identity_name       = "id-arc-enabled-sql-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
  prefix = "arc-sql-${var.environment}"
}