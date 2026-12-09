locals {
  log_retention_days   = var.log_retention_days
  location             = var.location
  resource_group_name  = "rg-${var.workload}-${var.environment}"
  storage_account_name = lower(substr(replace("st${var.workload}${var.environment}", "-", ""), 0, 24))
  app_insights_name    = "appi-${var.workload}-${var.environment}"
  plan_name            = "plan-${var.workload}-${var.environment}"
  logic_app_name       = "logic-${var.workload}-${var.environment}"
  workspace_name       = "log-${var.workload}-${var.environment}"
  vnet_name            = "vnet-${var.workload}-${var.environment}"
  subnet_name          = "snet-logicapp-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
