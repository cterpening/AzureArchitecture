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
  default = "aks-dr"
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

# Primary resource group
resource "azurerm_resource_group" "primary" {
  name     = "rg-${var.workload}-primary-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Secondary resource group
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

# Container Registry (geo-replicated)
resource "azurerm_container_registry" "this" {
  name                = "acr${var.workload}${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  sku                 = "Premium"
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }

  georeplications {
    location                = var.location_secondary
    zone_redundancy_enabled = false
  }
}

resource "azurerm_monitor_diagnostic_setting" "acr" {
  name                       = "diag-acr"
  target_resource_id         = azurerm_container_registry.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }

  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# User-assigned managed identity (shared)
resource "azurerm_user_assigned_identity" "this" {
  name                = "uid-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  tags                = local.tags
}

# Primary AKS cluster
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

# Secondary AKS cluster (DR target — can run at reduced capacity)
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

# Azure Traffic Manager — DNS-based failover routing
resource "azurerm_traffic_manager_profile" "this" {
  name                   = "tm-${var.workload}-${var.environment}"
  resource_group_name    = azurerm_resource_group.primary.name
  traffic_routing_method = "Priority"
  tags                   = local.tags

  dns_config {
    relative_name = "${var.workload}-${var.environment}"
    ttl           = 30
  }

  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    tolerated_number_of_failures = 3
  }
}

resource "azurerm_monitor_diagnostic_setting" "tm" {
  name                       = "diag-tm"
  target_resource_id         = azurerm_traffic_manager_profile.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "ProbeHealthStatusEvents"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

output "primary_aks_fqdn" {
  value = azurerm_kubernetes_cluster.primary.fqdn
}

output "secondary_aks_fqdn" {
  value = azurerm_kubernetes_cluster.secondary.fqdn
}

output "container_registry_login_server" {
  value = azurerm_container_registry.this.login_server
}

output "traffic_manager_fqdn" {
  value = azurerm_traffic_manager_profile.this.fqdn
}
