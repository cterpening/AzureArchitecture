# Data source for current client configuration
data "azurerm_client_config" "current" {}

# Random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

# Regional configuration
locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  environment        = var.environment
  regions = {
    primary = {
      location = var.primary_location
      priority = 1
    }
    secondary = {
      location = var.secondary_location
      priority = 2
    }
  }
}