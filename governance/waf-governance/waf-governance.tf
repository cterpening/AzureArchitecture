# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_management_group_policy_assignment" "require_tags" {
  count                = 0 # Set to 1 when a management group ID is provided
  name                 = "require-caf-tags-${local.environment}"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/96670d01-0a4d-4649-9c89-2d3abc0a5025"
  management_group_id  = "/providers/Microsoft.Management/managementGroups/placeholder"
  location             = local.location
  description          = "Require CAF mandatory tags on all resource groups"

  identity {
    type = "SystemAssigned"
  }
}