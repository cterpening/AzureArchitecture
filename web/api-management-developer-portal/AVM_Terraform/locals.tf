locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-api-management-developer-portal-${var.environment}"
  log_analytics_name  = "log-api-management-developer-portal-${var.environment}"
  identity_name       = "id-api-management-developer-portal-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "apim-portal"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
