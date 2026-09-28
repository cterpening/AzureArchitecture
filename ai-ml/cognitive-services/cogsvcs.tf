###############################################################################
# Cognitive Services multi-service account
# kind = "CognitiveServices" gives access to all AI services under one endpoint
###############################################################################
resource "azurerm_cognitive_account" "main" {
  name                = local.account_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  kind                = "CognitiveServices"
  sku_name            = var.sku
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }

  public_network_access_enabled = true
  custom_subdomain_name         = local.account_name
}

###############################################################################
# Diagnostic Settings (optional)
###############################################################################
resource "azurerm_monitor_diagnostic_setting" "cogsvcs" {
  count                      = var.log_analytics_workspace_id != "" ? 1 : 0
  name                       = "diag-${local.account_name}"
  target_resource_id         = azurerm_cognitive_account.main.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "Audit"
  }

  enabled_log {
    category = "RequestResponse"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
