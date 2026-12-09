###############################################################################
# Cognitive Services multi-service account
# kind = "CognitiveServices" gives access to all AI services under one endpoint
###############################################################################
module "cognitive_main" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                          = local.account_name
  location                      = azurerm_resource_group.main.location
  kind                          = "CognitiveServices"
  sku_name                      = var.sku
  tags                          = local.tags
  public_network_access_enabled = true
  custom_subdomain_name         = local.account_name
  parent_id                     = azurerm_resource_group.main.id
  managed_identities            = { system_assigned = true }
  enable_telemetry              = var.enable_avm_telemetry
}

###############################################################################
# Diagnostic Settings (optional)
###############################################################################
resource "azurerm_monitor_diagnostic_setting" "cogsvcs" {
  count                      = var.log_analytics_workspace_id != "" ? 1 : 0
  name                       = "diag-${local.account_name}"
  target_resource_id         = module.cognitive_main.resource_id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "Audit"
  }

  enabled_log {
    category = "RequestResponse"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
