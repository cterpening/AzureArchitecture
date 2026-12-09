# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_policy_definition" "require_tags" {
  name         = "require-mandatory-caf-tags-${local.resource_suffix}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Require mandatory CAF tags on resources"
  description  = "Denies creation of resources missing mandatory CAF tags: Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification"

  metadata = jsonencode({
    category = "Tags"
    version  = "1.0.0"
  })

  policy_rule = jsonencode({
    if = {
      anyOf = [
        { field = "tags['Environment']", exists = "false" },
        { field = "tags['Workload']", exists = "false" },
        { field = "tags['ManagedBy']", exists = "false" },
        { field = "tags['Owner']", exists = "false" },
        { field = "tags['CostCenter']", exists = "false" },
        { field = "tags['DataClassification']", exists = "false" }
      ]
    }
    then = {
      effect = "Deny"
    }
  })
}

resource "azurerm_policy_definition" "allowed_locations" {
  name         = "allowed-locations-${local.resource_suffix}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Restrict resource deployment to approved regions"
  description  = "Denies deployment to regions not in the approved allow-list"

  metadata = jsonencode({
    category = "General"
    version  = "1.0.0"
  })

  parameters = jsonencode({
    allowedLocations = {
      type         = "Array"
      metadata     = { displayName = "Allowed Locations" }
      defaultValue = ["eastus", "eastus2", "westeurope", "northeurope"]
    }
  })

  policy_rule = jsonencode({
    if = {
      not = {
        field = "location"
        in    = "[parameters('allowedLocations')]"
      }
    }
    then = {
      effect = "Deny"
    }
  })
}

resource "azurerm_policy_set_definition" "caf_baseline" {
  name         = "caf-baseline-governance-${local.resource_suffix}"
  policy_type  = "Custom"
  display_name = "CAF Baseline Governance Initiative"
  description  = "Combines mandatory tag enforcement and location restriction"

  metadata = jsonencode({
    category = "Governance"
    version  = "1.0.0"
  })

  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.require_tags.id
    reference_id         = "require-caf-tags"
  }

  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.allowed_locations.id
    reference_id         = "restrict-locations"

    parameter_values = jsonencode({
      allowedLocations = {
        value = ["eastus", "eastus2", "westeurope", "northeurope"]
      }
    })
  }
}

module "assignment_caf_baseline" {
  source  = "Azure/avm-ptn-policyassignment/azurerm"
  version = "0.2.2"

  name                 = "caf-baseline-assign-${local.resource_suffix}"
  policy_definition_id = azurerm_policy_set_definition.caf_baseline.id
  display_name         = "CAF Baseline Governance \u2014 ${var.project_name}"
  description          = "Enforces mandatory CAF tags and approved Azure regions"
  scope                = azurerm_resource_group.main.id
  location             = azurerm_resource_group.main.location
  enable_telemetry     = var.enable_avm_telemetry
}
