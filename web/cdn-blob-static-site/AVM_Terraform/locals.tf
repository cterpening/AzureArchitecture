locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-cdn-blob-static-site-${var.environment}"
  log_analytics_name  = "log-cdn-blob-static-site-${var.environment}"
  identity_name       = "id-cdn-blob-static-site-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Public"
  }
  prefix       = "cdn-static-${var.environment}"
  storage_name = "st${replace(local.prefix, "-", "")}"
}
