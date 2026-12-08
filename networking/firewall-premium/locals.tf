locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_group_name = "rg-${var.workload}-${var.environment}"
  vnet_name           = "vnet-${var.workload}-${var.environment}"
  fw_subnet           = "AzureFirewallSubnet"
  fw_mgmt_subnet      = "AzureFirewallManagementSubnet"
  pip_name            = "pip-fw-${var.workload}-${var.environment}"
  pip_mgmt_name       = "pip-fw-mgmt-${var.workload}-${var.environment}"
  fw_name             = "afw-${var.workload}-${var.environment}"
  fw_policy_name      = "afwp-${var.workload}-${var.environment}"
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
