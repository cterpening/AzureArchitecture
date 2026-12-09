terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azapi = {
      source  = "azure/azapi"
      version = "= 1.15.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 3.117.1"
    }
  }
}

provider "azurerm" {
  features {}
}