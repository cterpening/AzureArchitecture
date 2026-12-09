terraform {
  required_version = ">= 1.12, < 2.0"
  required_providers {
    time = { source = "hashicorp/time", version = "= 0.14.2" }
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
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-firewall-premium"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}
