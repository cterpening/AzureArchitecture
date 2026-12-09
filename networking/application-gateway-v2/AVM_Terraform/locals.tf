locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-application-gateway-v2-${var.environment}"
  log_analytics_name  = "log-application-gateway-v2-${var.environment}"
  identity_name       = "id-application-gateway-v2-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "appgw"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
