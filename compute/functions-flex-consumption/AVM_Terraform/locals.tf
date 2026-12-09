locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  plan_name           = "asp-flex-${var.workload}-${var.environment}"
  func_name           = "func-${var.workload}-${var.environment}"
  storage_name        = lower(substr(replace("stflex${var.workload}${var.environment}", "-", ""), 0, 24))
  workspace_name      = "log-${var.workload}-${var.environment}"
  appi_name           = "appi-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
