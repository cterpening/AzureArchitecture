# ============================================================================
# Terraform Configuration
# ============================================================================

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
# - locals.tf            : Local values, data sources, and random suffix
# - resource-group.tf    : Resource group definition
# - monitoring.tf        : Log Analytics and Application Insights
# - storage.tf           : Storage account and containers
# - event-grid.tf        : Event Grid topic and subscriptions
# - service-bus.tf       : Service Bus namespace, topics, and subscriptions
# - key-vault.tf         : Key Vault and secrets
# - function-apps.tf     : App Service Plan and Function Apps
# - logic-apps.tf        : Logic Apps workflow (optional)
# - rbac.tf              : Role assignments for managed identities
# - variables.tf         : Input variable declarations
# - outputs.tf           : Output value declarations
# ============================================================================
