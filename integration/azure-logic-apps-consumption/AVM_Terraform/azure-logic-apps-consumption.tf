# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "workflow_main" {
  source  = "Azure/avm-res-logic-workflow/azurerm"
  version = "0.2.0"

  name                = "la-consumption-${var.environment}"
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  managed_identities  = { system_assigned = true }
  resource_group_id   = azurerm_resource_group.main.id
  enable_telemetry    = false
}

data "azurerm_logic_app_workflow" "main_export" {
  name                = module.workflow_main.resource.name
  resource_group_name = azurerm_resource_group.main.name
}
