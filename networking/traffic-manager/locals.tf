locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  primary_app_name    = "app-${var.workload}-primary-${var.environment}"
  secondary_app_name  = "app-${var.workload}-secondary-${var.environment}"
  primary_plan_name   = "plan-${var.workload}-primary-${var.environment}"
  secondary_plan_name = "plan-${var.workload}-secondary-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
