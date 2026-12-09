locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-static-web-apps-api-${var.environment}"
  log_analytics_name  = "log-azure-static-web-apps-api-${var.environment}"
  identity_name       = "id-azure-static-web-apps-api-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "static-web-api"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "public"
  }
}
