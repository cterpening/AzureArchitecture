# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "databricks_main" {
  source  = "Azure/avm-res-databricks-workspace/azurerm"
  version = "0.6.0"

  name                = "dbw-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "premium"
  tags                = local.tags
  custom_parameters   = { no_public_ip = true }
  enable_telemetry    = var.enable_avm_telemetry
}
