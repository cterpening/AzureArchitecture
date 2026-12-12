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
module "grafana" {
  source  = "Azure/avm-res-dashboard-grafana/azurerm"
  version = "0.1.0"

  name                              = local.grafana_name
  location                          = azurerm_resource_group.main.location
  sku                               = "Standard"
  grafana_major_version             = "12"
  zone_redundancy_enabled           = false
  api_key_enabled                   = false
  deterministic_outbound_ip_enabled = false
  public_network_access_enabled     = true
  tags                              = local.tags
  parent_id                         = azurerm_resource_group.main.id
  managed_identities = {
    system_assigned = true
  }
  azure_monitor_workspace_integrations = {
    prometheus = {
      resource_id = azurerm_monitor_workspace.prometheus.id
    }
  }
  count            = var.grafana_sku == "Standard" ? 1 : 0
  enable_telemetry = var.enable_avm_telemetry
}

# The published module supports the Standard SKU. Retain the original path for the legacy SKU.
resource "azurerm_dashboard_grafana" "legacy" {
  count = var.grafana_sku == "Standard" ? 0 : 1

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
  principal_id         = (var.grafana_sku == "Standard" ? module.grafana[0].system_assigned_mi_principal_id : azurerm_dashboard_grafana.legacy[0].identity[0].principal_id)
}

###############################################################################
# RBAC: Grafana Admin for specified object IDs (optional)
###############################################################################
resource "azurerm_role_assignment" "grafana_admins" {
  count                = length(var.grafana_admin_object_ids)
  scope                = (var.grafana_sku == "Standard" ? module.grafana[0].resource_id : azurerm_dashboard_grafana.legacy[0].id)
  role_definition_name = "Grafana Admin"
  principal_id         = var.grafana_admin_object_ids[count.index]
}
