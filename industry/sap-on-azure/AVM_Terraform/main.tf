terraform {
  required_version = ">= 1.16, < 2.0"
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
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
    virtual_machine {
      delete_os_disk_on_deletion     = true
      graceful_shutdown              = false
      skip_shutdown_and_force_delete = false
    }
  }
}

# File layout:
#
# main.tf            - Terraform and provider configuration (this file)
# locals.tf          - Local values, naming, and tag merge
# variables.tf       - Input variable declarations
# resource-group.tf  - Resource group
# networking.tf      - VNet, subnets, NSGs, optional Azure Bastion
# compute-ascs.tf    - SAP ASCS/ERS VMs, availability set, internal LB
# compute-app.tf     - SAP Application Server VMs, availability set
# compute-hana.tf    - SAP HANA DB VMs, availability set, internal LB
# storage-anf.tf     - Azure NetApp Files (conditional)
# key-vault.tf       - Key Vault for SAP secrets
# monitoring.tf      - Log Analytics workspace, diagnostic settings
# outputs.tf         - Output value declarations
# terraform.tfvars.example
