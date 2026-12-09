locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  namespace_name      = "evhns-${var.workload}-${var.environment}"
  eventhub_name       = "evh-${var.workload}-${var.environment}"
  adls_name           = lower(substr(replace("dls${var.workload}${var.environment}", "-", ""), 0, 24))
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
