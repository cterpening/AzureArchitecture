locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-postgresql-geo-redundant-${var.environment}"
  log_analytics_name  = "log-azure-postgresql-geo-redundant-${var.environment}"
  identity_name       = "id-azure-postgresql-geo-redundant-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "postgresql-geo"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "confidential"
  }
}
