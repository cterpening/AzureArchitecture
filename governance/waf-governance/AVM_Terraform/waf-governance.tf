# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "require_tags" {
  source  = "Azure/avm-ptn-policyassignment/azurerm"
  version = "0.2.2"

  count                = 0 # Activate only after replacing the original management-group placeholder.
  name                 = "require-caf-tags-${var.environment}"
  scope                = "/providers/Microsoft.Management/managementGroups/placeholder"
  location             = local.location
  description          = "Require CAF mandatory tags on all resource groups"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/96670d01-0a4d-4649-9c89-2d3abc0a5025"
  identity             = { type = "SystemAssigned" }
  enable_telemetry     = var.enable_avm_telemetry
}
