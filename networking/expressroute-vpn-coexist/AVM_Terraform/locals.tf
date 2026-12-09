locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-expressroute-vpn-coexist-${var.environment}"
  log_analytics_name  = "log-expressroute-vpn-coexist-${var.environment}"
  identity_name       = "id-expressroute-vpn-coexist-${var.environment}"

  name_prefix = "${var.workload}-${var.environment}-${random_string.suffix.result}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
