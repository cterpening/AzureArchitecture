# ---------------------------------------------------------------------------
# Managed identity used by the Arc onboarding workflow
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "arc_onboarding" {
  name                = local.uami_onboarding_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_role_assignment" "arc_onboarding_role" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Azure Connected Machine Onboarding"
  principal_id         = azurerm_user_assigned_identity.arc_onboarding.principal_id
}

resource "azurerm_role_assignment" "arc_law_contributor" {
  count = var.enable_monitoring ? 1 : 0

  scope                = azurerm_log_analytics_workspace.main[0].id
  role_definition_name = "Log Analytics Contributor"
  principal_id         = azurerm_user_assigned_identity.arc_onboarding.principal_id
}

# ---------------------------------------------------------------------------
# Arc-enabled server resources
#
# These represent on-premises machines that have already been connected via
# the Connected Machine agent.  Import each machine after running the
# onboarding script:
#
#   terraform import \
#     'data.azurerm_arc_machine.servers["<name>"]' \
#     /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.HybridCompute/machines/<name>
# ---------------------------------------------------------------------------

data "azurerm_arc_machine" "servers" {
  for_each = local.arc_server_map

  name                = each.value.name
  resource_group_name = azurerm_resource_group.main.name
}

# ---------------------------------------------------------------------------
# Monitoring agent extension on Arc servers
# ---------------------------------------------------------------------------

resource "azurerm_arc_machine_extension" "mma" {
  for_each = local.arc_server_map

  name           = "MicrosoftMonitoringAgent"
  arc_machine_id = data.azurerm_arc_machine.servers[each.key].id
  location       = coalesce(each.value.location, local.location)
  publisher      = "Microsoft.EnterpriseCloud.Monitoring"
  type           = each.value.os_type == "windows" ? "MicrosoftMonitoringAgent" : "OmsAgentForLinux"

  settings = jsonencode({
    workspaceId = try(azurerm_log_analytics_workspace.main[0].workspace_id, null)
  })

  protected_settings = jsonencode({
    workspaceKey = try(azurerm_log_analytics_workspace.main[0].primary_shared_key, null)
  })

  tags = local.tags

  depends_on = [data.azurerm_arc_machine.servers]
}

# ---------------------------------------------------------------------------
# Dependency agent extension (required for VM Insights map view)
# ---------------------------------------------------------------------------

resource "azurerm_arc_machine_extension" "dependency_agent" {
  for_each = local.arc_server_map

  name           = "DependencyAgentLinux"
  arc_machine_id = data.azurerm_arc_machine.servers[each.key].id
  location       = coalesce(each.value.location, local.location)
  publisher      = "Microsoft.Azure.Monitoring.DependencyAgent"
  type           = each.value.os_type == "windows" ? "DependencyAgentWindows" : "DependencyAgentLinux"

  tags = local.tags

  depends_on = [azurerm_arc_machine_extension.mma]
}
