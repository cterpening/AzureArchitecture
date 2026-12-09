locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-ddos-ip-protection-${var.environment}"
  log_analytics_name  = "log-azure-ddos-ip-protection-${var.environment}"
  identity_name       = "id-azure-ddos-ip-protection-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "ddos-protection"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
