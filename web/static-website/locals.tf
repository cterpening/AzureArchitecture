locals {
  environment        = var.environment
  location           = var.location
  log_retention_days = var.log_retention_days
}
# Data source for current client configuration
data "azurerm_client_config" "current" {}

# Random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}