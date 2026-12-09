# Serverless API with Azure Functions and API Management
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and data sources
# - resource-group.tf: Resource group definition
# - monitoring.tf: Log Analytics and Application Insights
# - storage.tf: Storage account for Functions
# - key-vault.tf: Key Vault and access policies
# - function-app.tf: App Service Plan and Function App
# - api-management.tf: API Management and related resources
# - cosmos-db.tf: Optional Cosmos DB resources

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
    time = {
      source  = "hashicorp/time"
      version = "= 0.14.2"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}
