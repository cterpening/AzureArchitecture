locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-lighthouse-${var.environment}"
  log_analytics_name  = "log-azure-lighthouse-${var.environment}"
  identity_name       = "id-azure-lighthouse-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "azure-lighthouse"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}