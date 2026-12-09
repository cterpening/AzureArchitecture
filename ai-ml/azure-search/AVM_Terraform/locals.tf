locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-search-${var.environment}"
  log_analytics_name  = "log-azure-search-${var.environment}"
  identity_name       = "id-azure-search-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "aisearch"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
