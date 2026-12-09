locals {
  log_retention_days   = var.log_retention_days
  location             = var.location
  resource_group_name  = "rg-${var.workload}-${var.environment}"
  network_watcher_name = "nw-${var.workload}-${var.environment}"
  vnet_name            = "vnet-${var.workload}-${var.environment}"
  nsg_name             = "nsg-${var.workload}-${var.environment}"
  storage_name         = lower(substr(replace("stnw${var.workload}${var.environment}", "-", ""), 0, 24))
  workspace_name       = "log-${var.workload}-${var.environment}"
  flow_log_name        = "fl-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
