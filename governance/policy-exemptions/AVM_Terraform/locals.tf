locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-policy-exemptions-${var.environment}"
  log_analytics_name  = "log-policy-exemptions-${var.environment}"
  identity_name       = "id-policy-exemptions-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "policy-exemptions"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
