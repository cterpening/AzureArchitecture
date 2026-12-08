# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_sentinel_log_analytics_workspace_onboarding" "main" {
  workspace_id = one(azurerm_log_analytics_workspace.sentinel[*].id)
}

resource "azurerm_sentinel_alert_rule_scheduled" "brute_force" {
  name                       = "rule-brute-force-signins"
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.sentinel[*].id)
  display_name               = "Brute Force Sign-in Attempt Detected"
  severity                   = "High"
  enabled                    = true
  query_frequency            = "PT1H"
  query_period               = "PT1H"

  query = <<-EOT
    SigninLogs
    | where ResultType != "0"
    | summarize FailedAttempts = count() by UserPrincipalName, IPAddress, bin(TimeGenerated, 1h)
    | where FailedAttempts > 10
  EOT

  trigger_operator  = "GreaterThan"
  trigger_threshold = 0

  suppression_enabled  = false
  suppression_duration = "PT1H"

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_watchlist" "trusted_ips" {
  name                       = "TrustedIPRanges"
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.sentinel[*].id)
  display_name               = "Trusted IP Ranges"
  item_search_key            = "IPRange"

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_automation_account" "main" {
  name                = local.automation_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "Basic"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}