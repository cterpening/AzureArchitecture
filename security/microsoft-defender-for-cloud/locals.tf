locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-microsoft-defender-for-cloud-${var.environment}"
  log_analytics_name  = "log-microsoft-defender-for-cloud-${var.environment}"
  identity_name       = "id-microsoft-defender-for-cloud-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "defender-for-cloud"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}