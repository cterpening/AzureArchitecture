locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-deployment-stamps-${var.environment}"
  log_analytics_name  = "log-deployment-stamps-${var.environment}"
  identity_name       = "id-deployment-stamps-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
  stamps = [for i in range(var.stamp_count) : {
    index = i
    name  = format("%02d", i + 1)
  }]
}
