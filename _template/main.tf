terraform {
  required_version = ">= 1.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      # Pin to the specific minor version you tested, e.g. ~> 3.116
      version = "~> 3.0"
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

# File layout:
#
# main.tf            - Terraform and provider configuration (this file)
# locals.tf          - Local values, data sources, and random suffix
# resource-group.tf  - Resource group
# monitoring.tf      - Log Analytics workspace and Application Insights
# variables.tf       - Input variable declarations
# outputs.tf         - Output value declarations
#
# Add one .tf file per service or logical group, e.g.:
#   storage.tf, app-service.tf, key-vault.tf, rbac.tf
