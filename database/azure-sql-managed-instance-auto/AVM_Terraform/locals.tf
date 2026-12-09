locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-sql-managed-instance-auto-${var.environment}"
  log_analytics_name  = "log-azure-sql-managed-instance-auto-${var.environment}"
  identity_name       = "id-azure-sql-managed-instance-auto-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "sql-mi-auto"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "confidential"
  }
}
