# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "factory_main" {
  source  = "Azure/avm-res-datafactory-factory/azurerm"
  version = "0.3.0"

  name                = "adf-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  managed_identities  = { system_assigned = true }
  enable_telemetry    = var.enable_avm_telemetry
}
