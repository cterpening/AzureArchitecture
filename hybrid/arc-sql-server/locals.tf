locals {
  resource_group_name = "rg-${var.workload}-${var.environment}"
  log_workspace_name  = "log-${var.workload}-${var.environment}"
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
