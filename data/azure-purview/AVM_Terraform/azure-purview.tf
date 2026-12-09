# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "purview_main" {
  source  = "Azure/avm-res-purview-account/azure"
  version = "0.1.0"

  name               = "purview-${var.environment}"
  location           = azurerm_resource_group.main.location
  tags               = local.tags
  managed_identities = { system_assigned = true }
  parent_id          = azurerm_resource_group.main.id
  enable_telemetry   = var.enable_avm_telemetry
}

data "azapi_resource" "purview_main" {
  type                   = "Microsoft.Purview/accounts@2021-12-01"
  resource_id            = module.purview_main.resource_id
  response_export_values = ["identity.principalId", "properties.endpoints"]
}
