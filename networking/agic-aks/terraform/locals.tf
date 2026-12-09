locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  vnet_name           = "vnet-${var.workload}-${var.environment}"
  aks_name            = "aks-${var.workload}-${var.environment}"
  agw_name            = "agw-${var.workload}-${var.environment}"
  pip_name            = "pip-agw-${var.workload}-${var.environment}"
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
