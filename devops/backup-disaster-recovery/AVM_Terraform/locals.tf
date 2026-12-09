locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  # Primary region resources
  vault_primary_name = "rsv-${var.project_name}-primary-${local.resource_suffix}"
  log_analytics_name = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  # DR resources in secondary region
  vault_dr_name     = "rsv-${var.project_name}-dr-${local.resource_suffix}"
  dr_rg_name        = "rg-${var.project_name}-dr-${local.resource_suffix}"
  vnet_primary_name = "vnet-${var.project_name}-primary-${local.resource_suffix}"
  vnet_dr_name      = "vnet-${var.project_name}-dr-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}
