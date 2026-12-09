locals {
  environment        = var.environment
  location           = var.location
  log_retention_days = var.log_retention_days
}
# Data source for current Azure client configuration
data "azurerm_client_config" "current" {}

# Random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}
