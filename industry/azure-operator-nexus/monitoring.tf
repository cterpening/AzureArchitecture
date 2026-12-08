# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-azure-operator-nexus"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-azure-operator-nexus"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-azure-operator-nexus"
  target_resource_id         = "${azurerm_resource_group.main.id}/providers/Microsoft.NetworkCloud/clusters/${local.nexus_cluster_name}"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "CustomerContainerLogs"
  }

  enabled_log {
    category = "IdracContainerLogs"
  }

  enabled_log {
    category = "KubeAPIAudit"
  }

  enabled_log {
    category = "PlatformOperations"
  }

  enabled_log {
    category = "VMOrchestrationLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }

  depends_on = [azurerm_resource_group_template_deployment.nexus_cluster]
}
