# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_policy_definition" "inherit_rg_tags" {
  name         = "inherit-rg-tags-${local.environment}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Inherit Resource Group Tags"

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "tags['Environment']", exists = "false" }
      ]
    }
    then = {
      effect = "modify"
      details = {
        roleDefinitionIds = [
          "/providers/microsoft.authorization/roleDefinitions/b24988ac-6180-42a0-ab88-20f7382dd24c"
        ]
        operations = [
          {
            operation = "addOrReplace"
            field     = "tags['Environment']"
            value     = "[resourceGroup().tags['Environment']]"
          }
        ]
      }
    }
  })
}