locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  server_name         = "sql-${var.workload}-${var.environment}"
  db_name             = "sqldb-${var.workload}-${var.environment}"
  workspace_name      = "log-${var.workload}-${var.environment}"
  storage_name        = lower(substr(replace("stledger${var.workload}${var.environment}", "-", ""), 0, 24))

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
