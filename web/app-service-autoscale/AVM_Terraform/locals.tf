locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  plan_name           = "asp-${var.workload}-${var.environment}"
  app_name            = "app-${var.workload}-${var.environment}"
  autoscale_name      = "autoscale-${var.workload}-${var.environment}"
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
