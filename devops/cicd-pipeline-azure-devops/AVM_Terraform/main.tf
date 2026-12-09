/**
 * CI/CD Pipeline with Azure DevOps
 * 
 * This Terraform configuration provisions the Azure infrastructure required for a
 * CI/CD pipeline using Azure DevOps. It creates App Service, SQL Database, Key Vault,
 * and monitoring resources following best practices for DevOps deployments.
 *
 * Source: https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/devops-dotnet-baseline
 */

terraform {
  required_version = ">= 1.13.5, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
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
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}
