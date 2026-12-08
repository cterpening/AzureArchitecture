# Multi-Region Web Application on Azure
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and data sources
# - resource-group.tf: Resource group definition
# - monitoring.tf: Log Analytics and Application Insights
# - traffic-manager.tf: Traffic Manager profile
# - key-vault.tf: Regional Key Vaults and access policies
# - sql-database.tf: Regional SQL Servers and databases
# - app-service.tf: Regional App Service Plans and Web Apps

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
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