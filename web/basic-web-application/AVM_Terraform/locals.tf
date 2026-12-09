locals {
  environment        = var.environment
  location           = var.location
  log_retention_days = var.log_retention_days

  application_insights_app_settings = var.enable_monitoring ? {
    APPINSIGHTS_INSTRUMENTATIONKEY             = azurerm_application_insights.main[0].instrumentation_key
    APPLICATIONINSIGHTS_CONNECTION_STRING      = azurerm_application_insights.main[0].connection_string
    ApplicationInsightsAgent_EXTENSION_VERSION = "~3"
  } : {}
}
# Data source for current client configuration
data "azurerm_client_config" "current" {}

# Random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}
