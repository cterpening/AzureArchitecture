locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-dashboard-${var.environment}"
  log_analytics_name  = "log-azure-dashboard-${var.environment}"
  identity_name       = "id-azure-dashboard-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "azure-dashboard"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
