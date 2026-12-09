locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-event-grid-${var.environment}"
  log_analytics_name  = "log-azure-event-grid-${var.environment}"
  identity_name       = "id-azure-event-grid-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "eventgrid"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
