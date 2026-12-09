locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-service-bus-geo-dr-${var.environment}"
  log_analytics_name  = "log-azure-service-bus-geo-dr-${var.environment}"
  identity_name       = "id-azure-service-bus-geo-dr-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "service-bus-geo-dr"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
