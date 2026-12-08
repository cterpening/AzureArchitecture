data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"

  cae_name           = "cae-${var.project_name}-${var.environment}-${local.resource_suffix}"
  acr_name           = "acr${var.project_name}${local.resource_suffix}"
  storage_name       = "st${var.project_name}${local.resource_suffix}"
  key_vault_name     = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  app_insights_name  = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  identity_name      = "id-${var.project_name}-${var.environment}-${local.resource_suffix}"
  vnet_name          = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  sb_namespace_name  = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}
