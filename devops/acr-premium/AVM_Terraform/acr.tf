module "registry_main" {
  source  = "Azure/avm-res-containerregistry-registry/azurerm"
  version = "0.9.0"

  name                          = local.acr_name
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  tags                          = local.tags
  enable_telemetry              = var.enable_avm_telemetry
  sku                           = "Premium"
  admin_enabled                 = false
  public_network_access_enabled = true
  zone_redundancy_enabled       = false
  network_rule_bypass_option    = "AzureServices"
  retention_policy_in_days      = null
  managed_identities            = { system_assigned = true }
  georeplications               = [for region in var.geo_replication_locations : { location = region, zone_redundancy_enabled = false, regional_endpoint_enabled = true, tags = local.tags }]
}

resource "azurerm_monitor_diagnostic_setting" "acr" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-${local.acr_name}"
  target_resource_id         = module.registry_main.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }
  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
