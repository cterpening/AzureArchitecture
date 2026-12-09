# Event Hubs and Azure Functions - Performance and Scale
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and computed variables
# - resource-group.tf: Resource group definition
# - monitoring.tf: Log Analytics and Application Insights
# - event-hubs.tf: Event Hubs namespace and hub
# - storage.tf: Storage account and containers
# - function-app.tf: App Service Plan and Function App
# - diagnostics.tf: Diagnostic settings

terraform {
  required_version = ">= 1.12, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}
