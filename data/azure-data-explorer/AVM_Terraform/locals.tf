locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-data-explorer-${var.environment}"
  log_analytics_name  = "log-azure-data-explorer-${var.environment}"
  identity_name       = "id-azure-data-explorer-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "data-explorer"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
