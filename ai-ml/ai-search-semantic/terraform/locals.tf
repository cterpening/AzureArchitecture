locals {
  log_retention_days   = var.log_retention_days
  location             = var.location
  resource_group_name  = "rg-${var.workload}-${var.environment}"
  search_service_name  = "srch-${var.workload}-${var.environment}"
  storage_account_name = lower(substr(replace("st${var.workload}${var.environment}", "-", ""), 0, 24))
  identity_name        = "id-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
