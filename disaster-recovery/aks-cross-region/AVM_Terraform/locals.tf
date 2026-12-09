locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name  = "rg-aks-cross-region-${var.environment}"
  secondary_group_name = coalesce(var.secondary_resource_group_name, "rg-aks-cross-region-secondary-${var.environment}")
  log_analytics_name   = "log-aks-cross-region-${var.environment}"
  identity_name        = "id-aks-cross-region-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
