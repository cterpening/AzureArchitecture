resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_container" "batch_input" {
  name                  = "batch-input"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "batch_output" {
  name                  = "batch-output"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name               = local.openai_name
  location           = azurerm_resource_group.main.location
  kind               = "OpenAI"
  sku_name           = var.openai_sku
  tags               = local.tags
  parent_id          = azurerm_resource_group.main.id
  managed_identities = { system_assigned = true }
  enable_telemetry   = var.enable_avm_telemetry
}

resource "azurerm_monitor_diagnostic_setting" "openai" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-${local.openai_name}"
  target_resource_id         = module.cognitive_openai.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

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
