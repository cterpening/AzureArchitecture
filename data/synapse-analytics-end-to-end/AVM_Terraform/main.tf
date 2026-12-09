# CONSIDER: Microsoft Fabric — for new analytics projects, evaluate Microsoft Fabric before provisioning Synapse.
# Fabric unifies Synapse Spark, Data Warehouse, Data Factory, Power BI, and Real-Time Intelligence.
# Migration guide: https://learn.microsoft.com/en-us/fabric/data-warehouse/migration-synapse-dedicated-sql-pool-warehouse
# Azure Synapse Analytics remains fully supported; no forced migration required for existing workloads.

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
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }
  }
}
