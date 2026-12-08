locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-spring-apps-v2-${var.environment}"
  log_analytics_name  = "log-azure-spring-apps-v2-${var.environment}"
  identity_name       = "id-azure-spring-apps-v2-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
  prefix = "spring-${var.environment}"
}