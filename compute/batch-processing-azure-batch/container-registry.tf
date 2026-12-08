# Azure Container Registry (optional, for containerized workloads)
resource "azurerm_container_registry" "main" {
  count = var.enable_container_registry ? 1 : 0

  name                = local.container_registry_name
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  sku                 = var.container_registry_sku
  admin_enabled       = true

  dynamic "network_rule_set" {
    for_each = var.enable_vnet_integration || length(var.allowed_ip_ranges) > 0 ? [1] : []
    content {
      default_action = var.enable_vnet_integration ? "Deny" : "Allow"

      dynamic "virtual_network" {
        for_each = var.enable_vnet_integration ? [1] : []
        content {
          action    = "Allow"
          subnet_id = azurerm_subnet.batch[0].id
        }
      }

      dynamic "ip_rule" {
        for_each = var.allowed_ip_ranges
        content {
          action   = "Allow"
          ip_range = ip_rule.value
        }
      }
    }
  }

  tags = local.common_tags
}

# Grant Batch Pool Identity access to Container Registry
resource "azurerm_role_assignment" "batch_pool_acr" {
  count = var.enable_container_registry ? 1 : 0

  scope                = azurerm_container_registry.main[0].id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.batch_pool.principal_id
}

# Container Registry Diagnostic Settings
resource "azurerm_monitor_diagnostic_setting" "acr" {
  count = var.enable_monitoring && (var.enable_container_registry && var.enable_diagnostic_settings) ? 1 : 0

  name                       = "diag-acr"
  target_resource_id         = azurerm_container_registry.main[0].id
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