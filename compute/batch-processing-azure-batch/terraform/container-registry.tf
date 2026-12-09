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

      dynamic "ip_rule" {
        for_each = var.allowed_ip_ranges
        content {
          action   = "Allow"
          ip_range = ip_rule.value
        }
      }
    }
  }

  # Set the initial access policy during registry creation. The patch below owns
  # subsequent updates, including the subnet rule absent from AzureRM 5.
  lifecycle {
    ignore_changes = [network_rule_set]
    precondition {
      condition     = var.container_registry_sku == "Premium" || (!var.enable_vnet_integration && length(var.allowed_ip_ranges) == 0)
      error_message = "ACR subnet and IP access rules require the Premium registry SKU."
    }
  }

  tags = local.common_tags
}

resource "azapi_update_resource" "registry_network_rules" {
  count       = var.enable_container_registry && var.container_registry_sku == "Premium" ? 1 : 0
  type        = "Microsoft.ContainerRegistry/registries@2021-08-01-preview"
  resource_id = azurerm_container_registry.main[0].id

  body = {
    properties = {
      networkRuleSet = {
        defaultAction       = var.enable_vnet_integration ? "Deny" : "Allow"
        ipRules             = [for cidr in var.allowed_ip_ranges : { action = "Allow", value = cidr }]
        virtualNetworkRules = var.enable_vnet_integration ? [{ action = "Allow", id = azurerm_subnet.batch[0].id }] : []
      }
    }
  }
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

  enabled_metric {
    category = "AllMetrics"
  }
}