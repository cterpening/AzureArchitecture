# Basic Web Application on Azure
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and data sources
# - resource-group.tf: Resource group definition
# - monitoring.tf: Log Analytics and Application Insights
# - key-vault.tf: Key Vault and access policies
# - sql-database.tf: SQL Server and database
# - app-service.tf: App Service Plan and Web App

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
    time = {
      source  = "hashicorp/time"
      version = "= 0.14.2"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    modtm = {
      source  = "Azure/modtm"
      version = "= 0.3.5"
    }
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}
