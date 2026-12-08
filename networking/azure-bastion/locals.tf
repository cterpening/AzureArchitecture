locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  vnet_name           = "vnet-${var.workload}-${var.environment}"
  bastion_subnet_name = "AzureBastionSubnet" # must be exactly this name
  vm_subnet_name      = "snet-vm-${var.workload}-${var.environment}"
  bastion_pip_name    = "pip-bastion-${var.workload}-${var.environment}"
  bastion_name        = "bas-${var.workload}-${var.environment}"
  vm_nsg_name         = "nsg-vm-${var.workload}-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
