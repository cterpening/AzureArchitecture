# Azure Container Registry (optional, for containerized workloads)
# This ARM version exposes both the subnet and IPv4 firewall rules used by the starter.
resource "azapi_resource" "registry" {
  count     = var.enable_container_registry ? 1 : 0
  type      = "Microsoft.ContainerRegistry/registries@2019-05-01"
  name      = local.container_registry_name
  parent_id = azurerm_resource_group.main.id
  location  = local.location
  tags      = local.common_tags
  body = {
    sku = { name = var.container_registry_sku }
    properties = merge({ adminUserEnabled = true }, var.enable_vnet_integration || length(var.allowed_ip_ranges) > 0 ? {
      networkRuleSet = {
        defaultAction       = var.enable_vnet_integration ? "Deny" : "Allow"
        virtualNetworkRules = var.enable_vnet_integration ? [{ action = "Allow", id = azurerm_subnet.batch[0].id }] : []
        ipRules             = [for cidr in var.allowed_ip_ranges : { action = "Allow", value = cidr }]
      }
    } : {})
  }
  response_export_values = ["properties.loginServer"]
}

data "azapi_resource_action" "registry_credentials" {
  count                            = var.enable_container_registry ? 1 : 0
  type                             = "Microsoft.ContainerRegistry/registries@2019-05-01"
  resource_id                      = azapi_resource.registry[0].id
  action                           = "listCredentials"
  method                           = "POST"
  sensitive_response_export_values = ["username", "passwords"]
}

# Grant Batch Pool Identity access to Container Registry
resource "azurerm_role_assignment" "batch_pool_acr" {
  count = var.enable_container_registry ? 1 : 0

  scope                = azapi_resource.registry[0].id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.batch_pool.principal_id
}

# Container Registry Diagnostic Settings
resource "azurerm_monitor_diagnostic_setting" "acr" {
  count = var.enable_monitoring && (var.enable_container_registry && var.enable_diagnostic_settings) ? 1 : 0

  name                       = "diag-acr"
  target_resource_id         = azapi_resource.registry[0].id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }

  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }

  metric {
    category = "AllMetrics"
  }
}
