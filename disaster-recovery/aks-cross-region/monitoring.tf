# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "law-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "acr" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-acr"
  target_resource_id         = azurerm_container_registry.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }

  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "uid-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "aks_primary" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-aks-primary"
  target_resource_id         = azurerm_kubernetes_cluster.primary.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "kube-apiserver"
  }

  enabled_log {
    category = "kube-controller-manager"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_diagnostic_setting" "aks_secondary" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-aks-secondary"
  target_resource_id         = azurerm_kubernetes_cluster.secondary.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "kube-apiserver"
  }

  enabled_log {
    category = "kube-controller-manager"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_diagnostic_setting" "tm" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-tm"
  target_resource_id         = azurerm_traffic_manager_profile.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ProbeHealthStatusEvents"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
# Keep the existing workload identity when upgrading a counted configuration.
moved {
  from = azurerm_user_assigned_identity.main[0]
  to   = azurerm_user_assigned_identity.main
}
