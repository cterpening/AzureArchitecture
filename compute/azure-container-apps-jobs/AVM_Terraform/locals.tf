locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-container-apps-jobs-${var.environment}"
  log_analytics_name  = "log-azure-container-apps-jobs-${var.environment}"
  identity_name       = "id-azure-container-apps-jobs-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "container-apps-jobs"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
