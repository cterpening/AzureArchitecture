# ============================================================================
# Terraform Configuration
# ============================================================================

terraform {
  required_version = ">= 1.0"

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
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}

# ============================================================================
# File Organization
# ============================================================================
# This Terraform configuration is organized into the following files:
#
# - main.tf              : Terraform and provider configuration (this file)
# - locals.tf            : Local values and computed naming
# - resource-group.tf    : Resource group definition
# - monitoring.tf        : Log Analytics and Application Insights
# - storage.tf           : Data Lake Storage Gen2 account and containers
# - key-vault.tf         : Optional Key Vault
# - rbac.tf              : Optional RBAC assignments
# - variables.tf         : Input variable declarations
# - outputs.tf           : Output value declarations
# ============================================================================