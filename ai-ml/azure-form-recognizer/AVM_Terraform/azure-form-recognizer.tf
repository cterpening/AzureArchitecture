# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "cognitive_main" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name               = "cog-docintell-${var.environment}"
  location           = azurerm_resource_group.main.location
  kind               = "FormRecognizer"
  sku_name           = "S0"
  tags               = local.tags
  parent_id          = azurerm_resource_group.main.id
  managed_identities = { system_assigned = true }
  enable_telemetry   = var.enable_avm_telemetry
}
