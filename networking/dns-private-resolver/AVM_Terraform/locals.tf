locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  vnet_name           = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resolver_name       = "dnsresolver-${var.project_name}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}
