# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "apim_main" {
  source  = "Azure/avm-res-apimanagement-service/azurerm"
  version = "0.10.0"

  name                = "apim-portal-${var.environment}"
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  managed_identities  = { system_assigned = true }
  publisher_email     = var.owner
  publisher_name      = "Contoso API Team"
  sku_name            = "Developer_1"
  enable_telemetry    = false
}
