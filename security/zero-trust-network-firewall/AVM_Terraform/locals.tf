data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  resource_suffix    = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  # CAF naming locals
  resource_group_name    = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  vnet_hub_name          = "vnet-hub-${var.project_name}-${var.environment}-${local.resource_suffix}"
  firewall_name          = "afw-${var.project_name}-${var.environment}-${local.resource_suffix}"
  firewall_policy_name   = "afwp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  firewall_pip_name      = "pip-afw-${var.project_name}-${var.environment}-${local.resource_suffix}"
  firewall_mgmt_pip_name = "pip-afwm-${var.project_name}-${var.environment}-${local.resource_suffix}"
  bastion_name           = "bas-${var.project_name}-${var.environment}-${local.resource_suffix}"
  bastion_pip_name       = "pip-bas-${var.project_name}-${var.environment}-${local.resource_suffix}"
  ddos_plan_name         = "ddos-${var.project_name}-${var.environment}-${local.resource_suffix}"
  key_vault_name         = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name     = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  identity_name          = "id-${var.project_name}-${var.environment}-${local.resource_suffix}"
  route_table_name       = "rt-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # NSG names
  nsg_workload_name   = "nsg-workload-${var.project_name}-${var.environment}-${local.resource_suffix}"
  nsg_management_name = "nsg-mgmt-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = var.owner
      CostCenter         = var.cost_center
      DataClassification = "Confidential"
    },
    var.tags
  )
}
