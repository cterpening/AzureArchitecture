locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  netapp_account_name = "anf-${var.workload}-${var.environment}"
  pool_name           = "pool-${var.workload}-${var.environment}"
  volume_name         = "vol-${var.workload}-${var.environment}"
  vnet_name           = "vnet-${var.workload}-${var.environment}"
  subnet_name         = "snet-netapp-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
