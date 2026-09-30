terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Virtual Network for VNet-injected containers
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "aci" {
  name                 = "snet-aci"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]

  delegation {
    name = "aci"
    service_delegation {
      name = "Microsoft.ContainerInstance/containerGroups"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
      ]
    }
  }
}

# ---------------------------------------------------------------------------
# Container Registry (private images)
# ---------------------------------------------------------------------------

resource "azurerm_container_registry" "main" {
  name                = "acr${var.project_name}${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  admin_enabled       = false
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# ---------------------------------------------------------------------------
# User-assigned identity for ACI to pull from ACR
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "aci" {
  name                = "id-${var.project_name}-aci-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_role_assignment" "aci_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.aci.principal_id
}

# ---------------------------------------------------------------------------
# Container Group — web workload (VNet-injected)
# ---------------------------------------------------------------------------

resource "azurerm_container_group" "web" {
  name                = "aci-web-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  ip_address_type     = "Private"
  subnet_ids          = [azurerm_subnet.aci.id]
  os_type             = "Linux"
  restart_policy      = "OnFailure"
  tags                = local.common_tags

  identity {
    type = "UserAssigned"
    identity_ids = [
      azurerm_user_assigned_identity.aci.id
    ]
  }

  image_registry_credential {
    server                    = azurerm_container_registry.main.login_server
    user_assigned_identity_id = azurerm_user_assigned_identity.aci.id
  }

  container {
    name   = "web"
    image  = "${azurerm_container_registry.main.login_server}/${var.container_image}"
    cpu    = var.container_cpu
    memory = var.container_memory_gb

    ports {
      port     = 80
      protocol = "TCP"
    }

    environment_variables = {
      ENVIRONMENT = var.environment
    }
  }

  diagnostics {
    log_analytics {
      workspace_id  = azurerm_log_analytics_workspace.main.workspace_id
      workspace_key = azurerm_log_analytics_workspace.main.primary_shared_key
    }
  }
}

# ---------------------------------------------------------------------------
# Container Group — sidecar init pattern (public image)
# ---------------------------------------------------------------------------

resource "azurerm_container_group" "init" {
  name                = "aci-init-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  ip_address_type     = "None"
  os_type             = "Linux"
  restart_policy      = "Never"
  tags                = local.common_tags

  container {
    name   = "init-job"
    image  = "mcr.microsoft.com/azure-cli:latest"
    cpu    = 0.5
    memory = 0.5

    commands = ["/bin/sh", "-c", "echo 'init completed'"]

    environment_variables = {
      ENVIRONMENT = var.environment
    }
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "container_image" {
  description = "Image to deploy (without registry prefix): e.g. myapp:latest"
  type        = string
  default     = "nginx:latest"
}

variable "container_cpu" {
  type    = number
  default = 1
}

variable "container_memory_gb" {
  type    = number
  default = 1.5
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "web_container_group_name" {
  value = azurerm_container_group.web.name
}

output "acr_login_server" {
  value = azurerm_container_registry.main.login_server
}

output "aci_subnet_id" {
  value = azurerm_subnet.aci.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-container-instances"
  target_resource_id         = azurerm_container_group.web.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

