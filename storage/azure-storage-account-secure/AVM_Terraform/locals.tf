locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-storage-account-secure-${var.environment}"
  log_analytics_name  = "log-azure-storage-account-secure-${var.environment}"
  identity_name       = "id-azure-storage-account-secure-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "secure-storage"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "confidential"
  }
}
