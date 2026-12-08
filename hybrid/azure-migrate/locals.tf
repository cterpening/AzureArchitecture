locals {
  log_retention_days   = var.log_retention_days
  location             = var.location
  resource_group_name  = "rg-${var.workload}-${var.environment}"
  migrate_project_name = "migproject-${var.workload}-${var.environment}"
  storage_account_name = "stmig${var.environment}${substr(md5(var.workload), 0, 6)}"
  log_workspace_name   = "log-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
