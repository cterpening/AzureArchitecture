# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "vault" {
  source  = "Azure/avm-res-keyvault-vault/azurerm"
  version = "0.13.2"

  name                           = local.kv_name
  location                       = azurerm_resource_group.main.location
  tenant_id                      = data.azurerm_client_config.current.tenant_id
  sku_name                       = "premium"
  purge_protection_enabled       = true
  soft_delete_retention_days     = 90
  public_network_access_enabled  = false
  tags                           = local.tags
  parent_id                      = azurerm_resource_group.main.id
  legacy_access_policies_enabled = false
  network_acls = {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
  enable_telemetry = var.enable_avm_telemetry
}
