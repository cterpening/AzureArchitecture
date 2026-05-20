# ---------------------------------------------------------------------------
# Azure Policy for Azure Arc governance
# ---------------------------------------------------------------------------

# Built-in initiative: "Configure Azure Arc-enabled machines"
data "azurerm_policy_set_definition" "arc_governance" {
  display_name = "Configure Azure Arc-enabled machines"
}

resource "azurerm_resource_group_policy_assignment" "arc_governance" {
  count = var.enable_policy_initiative ? 1 : 0

  name                 = "arc-governance-${local.name_prefix}"
  resource_group_id    = azurerm_resource_group.main.id
  policy_definition_id = data.azurerm_policy_set_definition.arc_governance.id
  description          = "Enforces baseline security and monitoring configuration on all Azure Arc-enabled machines."
  display_name         = "Arc Governance — ${var.project_name} ${var.environment}"

  identity {
    type = "SystemAssigned"
  }

  location = var.location
}

# Grant the policy identity the required role to remediate non-compliant resources
resource "azurerm_role_assignment" "policy_contributor" {
  count = var.enable_policy_initiative ? 1 : 0

  scope                = azurerm_resource_group.main.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_resource_group_policy_assignment.arc_governance[0].identity[0].principal_id
}

# ---------------------------------------------------------------------------
# Custom policy: require monitoring agent on all Arc-enabled servers
# ---------------------------------------------------------------------------

resource "azurerm_policy_definition" "require_mma" {
  name         = "require-mma-arc-${local.name_prefix}"
  policy_type  = "Custom"
  mode         = "All"
  display_name = "Arc servers must have the monitoring agent extension installed"
  description  = "Audits Azure Arc-enabled servers that are missing the Microsoft Monitoring Agent (MMA) extension."

  metadata = jsonencode({
    category = "Azure Arc"
    version  = "1.0.0"
  })

  policy_rule = jsonencode({
    if = {
      allOf = [
        {
          field  = "type"
          equals = "Microsoft.HybridCompute/machines"
        },
        {
          field    = "Microsoft.HybridCompute/machines/extensions[*].type"
          notIn    = ["MicrosoftMonitoringAgent", "OmsAgentForLinux"]
        }
      ]
    }
    then = {
      effect = "Audit"
    }
  })
}

resource "azurerm_resource_group_policy_assignment" "require_mma" {
  name                 = "require-mma-${local.name_prefix}"
  resource_group_id    = azurerm_resource_group.main.id
  policy_definition_id = azurerm_policy_definition.require_mma.id
  display_name         = "Arc servers must have monitoring agent"
}
