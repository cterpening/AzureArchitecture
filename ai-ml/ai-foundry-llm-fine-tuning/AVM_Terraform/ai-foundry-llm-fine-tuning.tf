# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.rg_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = true
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                       = local.kv_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 7
  tags                       = local.common_tags
}

module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = local.openai_name
  location              = azurerm_resource_group.main.location
  kind                  = "OpenAI"
  sku_name              = var.openai_sku
  custom_subdomain_name = local.openai_name
  tags                  = local.common_tags
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  enable_telemetry      = var.enable_avm_telemetry
}

module "ml_hub" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                          = local.hub_name
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  tags                          = local.common_tags
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
  application_insights          = { resource_id = azurerm_application_insights.main.id }
  key_vault                     = { resource_id = azurerm_key_vault.main.id }
  storage_account               = { resource_id = azurerm_storage_account.main.id }
  container_registry            = { resource_id = azurerm_container_registry.main.id }
  enable_telemetry              = var.enable_avm_telemetry
}
