locals {
  log_retention_days     = var.log_retention_days
  location               = var.location
  resource_group_name    = "rg-${var.workload}-${var.environment}"
  dr_resource_group_name = "rg-${var.workload}-dr-${var.environment}"
  vault_name             = "rsv-${var.workload}-${var.environment}"
  dr_vault_name          = "rsv-${var.workload}-dr-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
