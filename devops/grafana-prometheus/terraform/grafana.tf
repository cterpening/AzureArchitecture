###############################################################################
# Log Analytics Workspace (backing store for diagnostics)
###############################################################################
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

###############################################################################
# Azure Monitor Workspace (Prometheus-compatible metrics store)
###############################################################################
resource "azurerm_monitor_workspace" "prometheus" {
  name                = local.prometheus_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

###############################################################################
# Azure Managed Grafana
###############################################################################
resource "azurerm_dashboard_grafana" "main" {
  name                              = local.grafana_name
  location                          = azurerm_resource_group.main.location
  resource_group_name               = azurerm_resource_group.main.name
  sku                               = var.grafana_sku
  grafana_major_version             = "12"
  zone_redundancy_enabled           = false
  api_key_enabled                   = false
  deterministic_outbound_ip_enabled = false
  public_network_access_enabled     = true
  tags                              = local.tags

  identity {
    type = "SystemAssigned"
  }

  azure_monitor_workspace_integrations {
    resource_id = azurerm_monitor_workspace.prometheus.id
  }
}

###############################################################################
# RBAC: Grafana system identity → Monitoring Reader on the resource group
###############################################################################
data "azurerm_client_config" "current" {}

resource "azurerm_role_assignment" "grafana_monitoring_reader" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Monitoring Reader"
  principal_id         = azurerm_dashboard_grafana.main.identity[0].principal_id
}

###############################################################################
# RBAC: Grafana Admin for specified object IDs (optional)
###############################################################################
resource "azurerm_role_assignment" "grafana_admins" {
  count                = length(var.grafana_admin_object_ids)
  scope                = azurerm_dashboard_grafana.main.id
  role_definition_name = "Grafana Admin"
  principal_id         = var.grafana_admin_object_ids[count.index]
}
