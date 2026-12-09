locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-container-instances-${var.environment}"
  log_analytics_name  = "log-azure-container-instances-${var.environment}"
  identity_name       = "id-azure-container-instances-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "aci"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
