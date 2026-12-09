data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  environment         = var.environment
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # Hub VNet for private endpoint DNS resolution
  hub_vnet_name     = "vnet-hub-${var.project_name}-${var.environment}-${local.resource_suffix}"
  pe_subnet_name    = "snet-privateendpoints"
  dns_resolver_name = "dnspr-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # Storage and Key Vault for the hub
  storage_name   = "st${var.project_name}${local.resource_suffix}"
  key_vault_name = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # Log Analytics
  log_analytics_name = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  identity_name      = "id-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # Private DNS zones for common Azure services
  private_dns_zones = toset([
    "privatelink.blob.core.windows.net",
    "privatelink.file.core.windows.net",
    "privatelink.queue.core.windows.net",
    "privatelink.table.core.windows.net",
    "privatelink.vaultcore.azure.net",
    "privatelink.servicebus.windows.net",
    "privatelink.database.windows.net",
    "privatelink.documents.azure.com",
    "privatelink.search.windows.net",
    "privatelink.openai.azure.com",
    "privatelink.azurewebsites.net",
    "privatelink.azurecr.io",
  ])

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}
