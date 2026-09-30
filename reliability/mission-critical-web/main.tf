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

variable "location_secondary" {
  type    = string
  default = "westus2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "mc-web"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}

# Primary region resource group
resource "azurerm_resource_group" "primary" {
  name     = "rg-${var.workload}-primary-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Secondary region resource group
resource "azurerm_resource_group" "secondary" {
  name     = "rg-${var.workload}-secondary-${var.environment}"
  location = var.location_secondary
  tags     = local.tags
}

# Log Analytics (global)
resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# User-assigned managed identity (shared across regions)
resource "azurerm_user_assigned_identity" "this" {
  name                = "uid-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  tags                = local.tags
}

# Azure Front Door Premium (global load balancer + WAF)
resource "azurerm_cdn_frontdoor_profile" "this" {
  name                = "afd-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  sku_name            = "Premium_AzureFrontDoor"
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "afd" {
  name                       = "diag-afd"
  target_resource_id         = azurerm_cdn_frontdoor_profile.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "FrontDoorAccessLog"
  }

  enabled_log {
    category = "FrontDoorHealthProbeLog"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Primary region AKS cluster
resource "azurerm_kubernetes_cluster" "primary" {
  name                = "aks-${var.workload}-primary-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  dns_prefix          = "${var.workload}-primary"
  tags                = local.tags

  default_node_pool {
    name       = "systempool"
    node_count = 3
    vm_size    = "Standard_D4s_v3"
    zones      = ["1", "2", "3"]
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.this.id]
  }
}

resource "azurerm_monitor_diagnostic_setting" "aks_primary" {
  name                       = "diag-aks-primary"
  target_resource_id         = azurerm_kubernetes_cluster.primary.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "kube-apiserver"
  }

  enabled_log {
    category = "kube-controller-manager"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Secondary region AKS cluster
resource "azurerm_kubernetes_cluster" "secondary" {
  name                = "aks-${var.workload}-secondary-${var.environment}"
  location            = azurerm_resource_group.secondary.location
  resource_group_name = azurerm_resource_group.secondary.name
  dns_prefix          = "${var.workload}-secondary"
  tags                = local.tags

  default_node_pool {
    name       = "systempool"
    node_count = 3
    vm_size    = "Standard_D4s_v3"
    zones      = ["1", "2", "3"]
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.this.id]
  }
}

resource "azurerm_monitor_diagnostic_setting" "aks_secondary" {
  name                       = "diag-aks-secondary"
  target_resource_id         = azurerm_kubernetes_cluster.secondary.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "kube-apiserver"
  }

  enabled_log {
    category = "kube-controller-manager"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Cosmos DB with multi-region writes (active-active)
resource "azurerm_cosmosdb_account" "this" {
  name                = "cosmos-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  tags                = local.tags

  multiple_write_locations_enabled = true

  consistency_policy {
    consistency_level       = "BoundedStaleness"
    max_interval_in_seconds = 10
    max_staleness_prefix    = 200
  }

  geo_location {
    location          = var.location
    failover_priority = 0
    zone_redundant    = true
  }

  geo_location {
    location          = var.location_secondary
    failover_priority = 1
    zone_redundant    = true
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_monitor_diagnostic_setting" "cosmos" {
  name                       = "diag-cosmos"
  target_resource_id         = azurerm_cosmosdb_account.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "DataPlaneRequests"
  }

  metric {
    category = "Requests"
    enabled  = true
  }
}

output "resource_group_primary" {
  value = azurerm_resource_group.primary.name
}

output "aks_primary_fqdn" {
  value = azurerm_kubernetes_cluster.primary.fqdn
}

output "front_door_endpoint" {
  value = azurerm_cdn_frontdoor_profile.this.id
}
