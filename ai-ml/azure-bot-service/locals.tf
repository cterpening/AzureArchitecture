locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  bot_name            = "bot-${var.workload}-${var.environment}"
  storage_name        = lower(substr(replace("stbot${var.workload}${var.environment}", "-", ""), 0, 24))
  app_insights_name   = "appi-${var.workload}-${var.environment}"
  workspace_name      = "log-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
