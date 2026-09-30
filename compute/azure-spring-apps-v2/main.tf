terraform {
  required_version = ">= 1.3.0"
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

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------
variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "workload" {
  description = "Workload name"
  type        = string
  default     = "spring-apps"
}

variable "owner" {
  description = "Owner email"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center"
  type        = string
  default     = "CC-APP-004"
}

# ---------------------------------------------------------------------------
# Locals
# ---------------------------------------------------------------------------
locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
  prefix = "spring-${var.environment}"
}

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "rg" {
  name     = "rg-${local.prefix}"
  location = var.location
  tags     = local.tags
}

# ---------------------------------------------------------------------------
# Log Analytics Workspace
# ---------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "law" {
  name                = "law-${local.prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# Azure Spring Apps Service (Standard consumption / v2 model)
# ---------------------------------------------------------------------------
resource "azurerm_spring_cloud_service" "spring" {
  name                = "asa-${local.prefix}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location
  sku_name            = "S0"

  log_stream_public_endpoint_enabled = false

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Spring Apps Application
# ---------------------------------------------------------------------------
resource "azurerm_spring_cloud_app" "api" {
  name                = "api-service"
  resource_group_name = azurerm_resource_group.rg.name
  service_name        = azurerm_spring_cloud_service.spring.name

  identity {
    type = "SystemAssigned"
  }

  is_public = true
}

# ---------------------------------------------------------------------------
# Spring Apps Deployment (active deployment)
# ---------------------------------------------------------------------------
resource "azurerm_spring_cloud_java_deployment" "api_deployment" {
  name                = "default"
  spring_cloud_app_id = azurerm_spring_cloud_app.api.id
  instance_count      = 2
  jvm_options         = "-Xmx512m"
  runtime_version     = "Java_17"

  quota {
    cpu    = "500m"
    memory = "1Gi"
  }
}

# ---------------------------------------------------------------------------
# Spring Apps Active Deployment assignment
# ---------------------------------------------------------------------------
resource "azurerm_spring_cloud_active_deployment" "api_active" {
  spring_cloud_app_id = azurerm_spring_cloud_app.api.id
  deployment_name     = azurerm_spring_cloud_java_deployment.api_deployment.name
}

# ---------------------------------------------------------------------------
# Key Vault for application secrets
# ---------------------------------------------------------------------------
data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "kv" {
  name                       = "kv-${local.prefix}"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.rg.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
  enable_rbac_authorization  = true
  tags                       = local.tags
}

resource "azurerm_role_assignment" "spring_kv_secrets" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_spring_cloud_app.api.identity[0].principal_id
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "spring_service_name" {
  value = azurerm_spring_cloud_service.spring.name
}

output "api_app_url" {
  value = azurerm_spring_cloud_app.api.url
}

output "key_vault_uri" {
  value = azurerm_key_vault.kv.vault_uri
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-spring-apps-v2"
  target_resource_id         = azurerm_spring_cloud_service.spring.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

