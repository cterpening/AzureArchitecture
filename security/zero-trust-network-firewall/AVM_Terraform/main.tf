terraform {
  required_version = ">= 1.13.5, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 3.117.1"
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
    resource_group {
      prevent_deletion_if_contains_resources = false
    }

    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }

  }
}

# File layout:
#
# main.tf            - Terraform and provider configuration (this file)
# locals.tf          - Local values, data sources, and random suffix
# resource-group.tf  - Resource group
# networking.tf      - Hub VNet, subnets, NSGs, UDRs
# firewall.tf        - Azure Firewall Premium + Firewall Policy (IDPS, TLS Inspection)
# bastion.tf         - Azure Bastion for secure VM access
# ddos.tf            - Azure DDoS Protection Plan
# key-vault.tf       - Key Vault for certificate management
# monitoring.tf      - Log Analytics, Firewall diagnostic settings
# identity.tf        - User-assigned managed identity
# rbac.tf            - Role assignments
# outputs.tf         - Output values
# variables.tf       - Input variable declarations
