locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = var.origin_kind == "existing" ? "rg-azure-front-door-cdn-${var.environment}" : "rg-afd-${var.origin_kind}-${var.environment}"
  log_analytics_name  = "log-azure-front-door-cdn-${var.environment}"
  identity_name       = "id-azure-front-door-cdn-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "front-door-cdn"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "public"
  }
}
