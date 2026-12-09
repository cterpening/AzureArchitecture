locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-key-vault-advanced-${var.environment}"
  log_analytics_name  = "log-azure-key-vault-advanced-${var.environment}"
  identity_name       = "id-azure-key-vault-advanced-${var.environment}"

  kv_name = "kv-adv-${var.environment}-${substr(md5(var.environment), 0, 6)}"
  tags = {
    Environment        = var.environment
    Workload           = "kv-advanced"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "confidential"
  }
}
