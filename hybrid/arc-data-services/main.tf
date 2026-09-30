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
  default = "arc-data"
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

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

# Arc Data Controller — deployed via custom location on Arc-enabled Kubernetes
# The azurerm_arc_kubernetes_cluster resource requires a non-empty agent certificate
# in provider 3.x. We use an ARM template deployment to represent the data controller.
resource "azurerm_resource_group_template_deployment" "arc_data_controller" {
  name                = "arc-data-controller"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.AzureArcData/dataControllers"
        apiVersion = "2023-03-15-preview"
        name       = "arc-dc-${var.workload}-${var.environment}"
        location   = var.location
        extendedLocation = {
          name = "placeholder-custom-location"
          type = "CustomLocation"
        }
        properties = {
          infrastructure = "other"
          settings = {
            controller = {
              logs = {
                workerNodeLogsPort = 5558
              }
            }
          }
        }
      }
    ]
    outputs = {}
  })
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-arc-data-services"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-arc-data-services"
  target_resource_id         = azurerm_arc_machine.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

