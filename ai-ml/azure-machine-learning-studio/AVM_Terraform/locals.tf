locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-machine-learning-studio-${var.environment}"
  log_analytics_name  = "log-azure-machine-learning-studio-${var.environment}"
  identity_name       = "id-azure-machine-learning-studio-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "ml-studio"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
