locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-ai-content-safety-${var.environment}"
  log_analytics_name  = "log-ai-content-safety-${var.environment}"
  identity_name       = "id-ai-content-safety-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
  prefix = "acs-safe-${var.environment}"
}
