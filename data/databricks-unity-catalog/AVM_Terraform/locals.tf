locals {
  log_retention_days   = var.log_retention_days
  location             = var.location
  resource_group_name  = "rg-${var.workload}-${var.environment}"
  workspace_name       = "dbw-${var.workload}-${var.environment}"
  storage_account_name = "st${var.workload}${var.environment}uc"
  vnet_name            = "vnet-${var.workload}-${var.environment}"
  public_subnet_name   = "snet-dbx-pub-${var.environment}"
  private_subnet_name  = "snet-dbx-prv-${var.environment}"
  nsg_name             = "nsg-dbx-${var.workload}-${var.environment}"
  # Storage account name must be <= 24 chars, lowercase alphanumeric only
  safe_storage_name = lower(substr(replace("st${var.workload}${var.environment}uc", "-", ""), 0, 24))

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
