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
  default = "deploy-stamp"
}

variable "stamp_count" {
  type        = number
  default     = 2
  description = "Number of deployment stamps to create"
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
  stamps = [for i in range(var.stamp_count) : {
    index = i
    name  = format("%02d", i + 1)
  }]
}

# Global resource group for traffic manager + shared resources
resource "azurerm_resource_group" "global" {
  name     = "rg-${var.workload}-global-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Log Analytics (global)
resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.global.location
  resource_group_name = azurerm_resource_group.global.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

# Traffic Manager profile for routing across stamps
resource "azurerm_traffic_manager_profile" "this" {
  name                   = "tm-${var.workload}-${var.environment}"
  resource_group_name    = azurerm_resource_group.global.name
  traffic_routing_method = "Weighted"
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

# Per-stamp resource groups
resource "azurerm_resource_group" "stamp" {
  for_each = { for s in local.stamps : s.name => s }
  name     = "rg-${var.workload}-stamp${each.key}-${var.environment}"
  location = var.location
  tags     = merge(local.tags, { StampIndex = each.key })
}

# Per-stamp App Service Plan
resource "azurerm_service_plan" "stamp" {
  for_each            = { for s in local.stamps : s.name => s }
  name                = "asp-${var.workload}-stamp${each.key}-${var.environment}"
  resource_group_name = azurerm_resource_group.stamp[each.key].name
  location            = azurerm_resource_group.stamp[each.key].location
  os_type             = "Linux"
  sku_name            = "P1v3"
  tags                = merge(local.tags, { StampIndex = each.key })
}

# Per-stamp Linux Web App
resource "azurerm_linux_web_app" "stamp" {
  for_each            = { for s in local.stamps : s.name => s }
  name                = "app-${var.workload}-stamp${each.key}-${var.environment}"
  resource_group_name = azurerm_resource_group.stamp[each.key].name
  location            = azurerm_resource_group.stamp[each.key].location
  service_plan_id     = azurerm_service_plan.stamp[each.key].id
  tags                = merge(local.tags, { StampIndex = each.key })

  site_config {}

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_monitor_diagnostic_setting" "app" {
  for_each                   = { for s in local.stamps : s.name => s }
  name                       = "diag-app-stamp${each.key}"
  target_resource_id         = azurerm_linux_web_app.stamp[each.key].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "AppServiceHTTPLogs"
  }

  enabled_log {
    category = "AppServiceConsoleLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Per-stamp Traffic Manager endpoint
resource "azurerm_traffic_manager_azure_endpoint" "stamp" {
  for_each           = { for s in local.stamps : s.name => s }
  name               = "ep-stamp${each.key}"
  profile_id         = azurerm_traffic_manager_profile.this.id
  target_resource_id = azurerm_linux_web_app.stamp[each.key].id
  weight             = 100
}

output "traffic_manager_fqdn" {
  value = azurerm_traffic_manager_profile.this.fqdn
}

output "stamp_app_hostnames" {
  value = { for k, app in azurerm_linux_web_app.stamp : k => app.default_hostname }
}
