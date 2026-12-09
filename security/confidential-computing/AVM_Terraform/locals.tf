locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  vnet_name           = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  subnet_name         = "snet-confidential-${local.resource_suffix}"
  nsg_name            = "nsg-confidential-${local.resource_suffix}"
  vm_name             = "vm-cc-${local.resource_suffix}"
  nic_name            = "nic-cc-${local.resource_suffix}"
  disk_name           = "osdisk-cc-${local.resource_suffix}"
  kv_name             = "kv-${var.project_name}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  managed_identity    = "id-cc-${var.project_name}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }, var.tags)
}
