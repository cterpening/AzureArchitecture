terraform {
  required_version = ">= 1.3.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 5.16.0"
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
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# File layout:
#
# main.tf              - Terraform and provider configuration (this file)
# locals.tf            - Local values, data sources, and random suffix
# resource-group.tf    - Resource group
# iot-hub.tf           - IoT Hub + Device Provisioning Service
# event-hubs.tf        - Event Hubs Namespace + Hub (routing fan-out)
# storage.tf           - Storage Account (cold path telemetry archive)
# cosmos-db.tf         - Cosmos DB (warm path device state + events)
# stream-analytics.tf  - Stream Analytics job (real-time processing)
# functions.tf         - Azure Functions (event-driven processing)
# key-vault.tf         - Key Vault (secrets and certificates)
# monitoring.tf        - Log Analytics, Application Insights, diagnostic settings
# rbac.tf              - Role assignments for managed identities
# variables.tf         - Input variable declarations
# outputs.tf           - Output value declarations
