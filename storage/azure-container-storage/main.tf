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
  default = "container-storage"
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

resource "azurerm_kubernetes_cluster" "this" {
  name                = "aks-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  dns_prefix          = "aks-${var.workload}-${var.environment}"
  tags                = local.tags

  default_node_pool {
    name       = "system"
    node_count = 3
    vm_size    = "Standard_L8s_v3"
  }

  identity {
    type = "SystemAssigned"
  }
}

# Azure Container Storage — installed as a Kubernetes extension on AKS
# The extension resource type is not natively available in azurerm 3.x as
# azurerm_kubernetes_cluster_extension for azurecontainerstorage
resource "azurerm_resource_group_template_deployment" "container_storage_ext" {
  name                = "acs-extension"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.KubernetesConfiguration/extensions"
        apiVersion = "2023-05-01"
        name       = "azurecontainerstorage"
        scope      = azurerm_kubernetes_cluster.this.id
        properties = {
          extensionType           = "microsoft.azurecontainerstorage"
          autoUpgradeMinorVersion = true
          releaseTrain            = "stable"
          configurationSettings = {
            "global.cli.activeControl" = "true"
          }
        }
      }
    ]
    outputs = {}
  })

  depends_on = [azurerm_kubernetes_cluster.this]
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-container-storage"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-container-storage"
  target_resource_id         = azurerm_kubernetes_cluster.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

