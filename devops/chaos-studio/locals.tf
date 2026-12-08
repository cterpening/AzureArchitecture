locals {
  experiment_name     = "exp-${var.workload}-${var.environment}"
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  vnet_name           = "vnet-${var.workload}-${var.environment}"
  vm_name             = "vm-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
