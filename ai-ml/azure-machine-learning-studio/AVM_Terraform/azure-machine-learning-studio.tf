# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                     = "stoaml${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_key_vault" "main" {
  name                     = "kv-aml-${var.environment}"
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  tenant_id                = "00000000-0000-0000-0000-000000000000"
  sku_name                 = "standard"
  purge_protection_enabled = true
  tags                     = local.tags
}

module "ml_main" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                          = "aml-${var.environment}"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  tags                          = local.tags
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
  application_insights          = { resource_id = azurerm_application_insights.main.id }
  key_vault                     = { resource_id = azurerm_key_vault.main.id }
  storage_account               = { resource_id = azurerm_storage_account.main.id }
  enable_telemetry              = var.enable_avm_telemetry
}
