# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "cognitive_language" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = "lang-${var.environment}"
  location              = azurerm_resource_group.main.location
  kind                  = "TextAnalytics"
  sku_name              = "S"
  custom_subdomain_name = "lang-${var.environment}"
  tags                  = local.tags
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  enable_telemetry      = var.enable_avm_telemetry
}

module "cognitive_vision" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = "vision-${var.environment}"
  location              = azurerm_resource_group.main.location
  kind                  = "ComputerVision"
  sku_name              = "S1"
  custom_subdomain_name = "vision-${var.environment}"
  tags                  = local.tags
  parent_id             = azurerm_resource_group.main.id
  managed_identities    = { system_assigned = true }
  enable_telemetry      = var.enable_avm_telemetry
}
