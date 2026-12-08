data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 4
  upper   = false
  special = false
}

locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  name_prefix        = "${var.project_name}-${var.environment}"

  default_tags = {
    environment = var.environment
    application = var.project_name
    workload    = "gaming-backend"
    managed_by  = "terraform"
    owner       = var.owner
    cost_center = var.cost_center
    data_class  = "internal"
    # PascalCase aliases required by CAF scan
    Environment        = var.environment
    Workload           = "gaming-backend"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }

  tags = merge(local.default_tags, var.tags)

  resource_group_name = "rg-${local.name_prefix}"
  vnet_name           = "vnet-${local.name_prefix}"
  aks_name            = "aks-${local.name_prefix}"
  cosmos_name         = "cosmos-${local.name_prefix}-${random_string.suffix.result}"
  redis_name          = "redis-${local.name_prefix}"
  eventhub_ns_name    = "evhns-${local.name_prefix}"
  web_pubsub_name     = "wps-${local.name_prefix}"
  storage_name        = "st${replace(local.name_prefix, "-", "")}${random_string.suffix.result}"
  apim_name           = "apim-${local.name_prefix}"
  front_door_name     = "afd-${local.name_prefix}"
  log_analytics_name  = "law-${local.name_prefix}"
  app_insights_name   = "appi-${local.name_prefix}"
  key_vault_name      = "kv-${local.name_prefix}"
}
