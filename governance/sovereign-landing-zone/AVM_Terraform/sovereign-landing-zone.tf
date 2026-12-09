# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_key_vault" "main" {
  name                        = "kv-${var.workload}-${var.environment}"
  resource_group_name         = azurerm_resource_group.main.name
  location                    = azurerm_resource_group.main.location
  sku_name                    = "premium"
  tenant_id                   = "00000000-0000-0000-0000-000000000000"
  enabled_for_disk_encryption = true
  purge_protection_enabled    = true
  soft_delete_retention_days  = 90
  tags                        = local.tags
}

module "assignment_allowed_locations" {
  source  = "Azure/avm-ptn-policyassignment/azurerm"
  version = "0.2.2"

  name                 = "sovereign-allowed-locations"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c"
  display_name         = "Sovereign \u2014 Allowed locations"
  location             = local.location
  parameters = {
    listOfAllowedLocations = {
      value = ["usgovvirginia", "usgovtexas", "usgovarizona"]
    }
  }
  scope = "/subscriptions/00000000-0000-0000-0000-000000000000"
  identity = {
    type = "SystemAssigned"
  }
  enable_telemetry = var.enable_avm_telemetry
}
