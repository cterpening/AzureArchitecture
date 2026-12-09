# Static Website with Azure Static Web Apps
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and data sources
# - resource-group.tf: Resource group definition
# - static-web-app.tf: Static Web App and custom domain
# - monitoring.tf: Optional Log Analytics and Application Insights

terraform {
  required_version = ">= 1.1"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}
