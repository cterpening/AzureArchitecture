locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-virtual-network-manager-${var.environment}"
  log_analytics_name  = "log-azure-virtual-network-manager-${var.environment}"
  identity_name       = "id-azure-virtual-network-manager-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "vnetmgr"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
