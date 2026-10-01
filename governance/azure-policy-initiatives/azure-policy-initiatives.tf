# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_policy_definition" "require_tags" {
  name         = "require-mandatory-tags-${local.environment}"
  policy_type  = "Custom"
  mode         = "All"
  display_name = "Require Mandatory CAF Tags"

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "tags['Environment']", exists = "false" },
        { field = "tags['Workload']", exists = "false" }
      ]
    }
    then = {
      effect = "deny"
    }
  })
}

resource "azurerm_policy_set_definition" "caf_initiative" {
  name         = "caf-baseline-${local.environment}"
  policy_type  = "Custom"
  display_name = "CAF Baseline Initiative"

  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.require_tags.id
    reference_id         = "require-tags"
  }
}