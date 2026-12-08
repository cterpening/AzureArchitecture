locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-blueprints-${var.environment}"
  log_analytics_name  = "log-azure-blueprints-${var.environment}"
  identity_name       = "id-azure-blueprints-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "azure-blueprints"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
locals {
  blueprint_name = "bp-${var.workload}-${var.environment}"
}
