locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-batch-${var.environment}"
  log_analytics_name  = "log-azure-batch-${var.environment}"
  identity_name       = "id-azure-batch-${var.environment}"

  storage_name = "stbatch${var.environment}${substr(md5(var.environment), 0, 6)}"
  tags = {
    Environment        = var.environment
    Workload           = "batch"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
