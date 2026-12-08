locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-advisor-${var.environment}"
  log_analytics_name  = "log-azure-advisor-${var.environment}"
  identity_name       = "id-azure-advisor-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "azure-advisor"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
locals {
  action_group_name  = "ag-${var.workload}-${var.environment}"
  advisor_alert_name = "alert-advisor-${var.workload}-${var.environment}"
  log_workspace_name = "log-${var.workload}-${var.environment}"
}
