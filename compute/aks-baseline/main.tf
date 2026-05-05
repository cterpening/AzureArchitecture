# AKS Baseline Architecture
# This configuration has been refactored into separate files for better organization:
# - locals.tf: Local values and computed variables
# - resource-group.tf: Resource group definition
# - networking.tf: Virtual network and subnets
# - monitoring.tf: Log Analytics and diagnostics
# - container-registry.tf: Azure Container Registry
# - aks-cluster.tf: AKS cluster and node pools
# - rbac.tf: Role assignments
# - variables.tf: Input variables
# - outputs.tf: Output values

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 2.0"
    }
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id
  features {}
}