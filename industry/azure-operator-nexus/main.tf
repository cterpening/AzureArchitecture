terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "operator-nexus"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.workload}-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Azure Operator Nexus — Network Fabric Controller
# azurerm 3.x has no native resources for Operator Nexus.
# Using ARM template deployment to represent the fabric controller.
resource "azurerm_resource_group_template_deployment" "nexus_network_fabric_controller" {
  name                = "nexus-nfc"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.ManagedNetworkFabric/networkFabricControllers"
        apiVersion = "2023-06-15"
        name       = "nfc-${var.workload}-${var.environment}"
        location   = var.location
        tags       = local.tags
        properties = {
          infrastructureExpressRouteConnections = []
          workloadExpressRouteConnections       = []
          managedResourceGroupConfiguration = {
            name     = "mrg-${var.workload}-${var.environment}"
            location = var.location
          }
        }
      }
    ]
    outputs = {}
  })
}

# Nexus Cluster (bare-metal)
resource "azurerm_resource_group_template_deployment" "nexus_cluster" {
  name                = "nexus-cluster"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.NetworkCloud/clusters"
        apiVersion = "2023-07-01"
        name       = "nexus-cluster-${var.environment}"
        location   = var.location
        tags       = local.tags
        extendedLocation = {
          name = "placeholder-custom-location"
          type = "CustomLocation"
        }
        properties = {
          clusterType     = "SingleRack"
          clusterVersion  = "3.12.0"
          networkFabricId = "[resourceId('Microsoft.ManagedNetworkFabric/networkFabricControllers', 'nfc-${var.workload}-${var.environment}')]"
          aggregatorOrSingleRackDefinition = {
            networkRackId                     = "placeholder-rack-id"
            rackSerialNumber                  = "AA1234"
            rackSkuId                         = "compute-rack-sku"
            storageApplianceConfigurationData = []
            bareMetalMachineConfigurationData = []
          }
        }
      }
    ]
    outputs = {}
  })

  depends_on = [azurerm_resource_group_template_deployment.nexus_network_fabric_controller]
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-operator-nexus"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-operator-nexus"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-operator-nexus"
  target_resource_id         = azurerm_network_cloud_cluster.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

