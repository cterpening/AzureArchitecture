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
  default     = "aca-dapr"
}

variable "owner" {
  description = "Owner email"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center"
  type        = string
  default     = "CC-APP-003"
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
  prefix = "aca-dapr-${var.environment}"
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
# Container Apps Environment
# ---------------------------------------------------------------------------
resource "azurerm_container_app_environment" "env" {
  name                       = "cae-${local.prefix}"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.rg.name
  log_analytics_workspace_id = azurerm_log_analytics_workspace.law.id
  tags                       = local.tags
}

# ---------------------------------------------------------------------------
# Service Bus Namespace (Dapr pub/sub component)
# ---------------------------------------------------------------------------
resource "azurerm_servicebus_namespace" "sb" {
  name                = "sb-${local.prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_servicebus_topic" "orders" {
  name         = "orders"
  namespace_id = azurerm_servicebus_namespace.sb.id
}

resource "azurerm_servicebus_subscription" "processor" {
  name               = "processor-sub"
  topic_id           = azurerm_servicebus_topic.orders.id
  max_delivery_count = 3
}

# ---------------------------------------------------------------------------
# Container Registry
# ---------------------------------------------------------------------------
resource "azurerm_container_registry" "acr" {
  name                = "acr${replace(local.prefix, "-", "")}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.tags
}

# ---------------------------------------------------------------------------
# User-Assigned Managed Identity (for ACR pull + Service Bus)
# ---------------------------------------------------------------------------
resource "azurerm_user_assigned_identity" "aca_identity" {
  name                = "id-${local.prefix}-aca"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
  tags                = local.tags
}

resource "azurerm_role_assignment" "acr_pull" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.aca_identity.principal_id
}

resource "azurerm_role_assignment" "sb_data_owner" {
  scope                = azurerm_servicebus_namespace.sb.id
  role_definition_name = "Azure Service Bus Data Owner"
  principal_id         = azurerm_user_assigned_identity.aca_identity.principal_id
}

# ---------------------------------------------------------------------------
# Dapr Component: Service Bus pub/sub
# ---------------------------------------------------------------------------
resource "azurerm_container_app_environment_dapr_component" "pubsub" {
  name                         = "pubsub"
  container_app_environment_id = azurerm_container_app_environment.env.id
  component_type               = "pubsub.azure.servicebus.topics"
  version                      = "v1"
  ignore_errors                = false

  metadata {
    name  = "namespaceName"
    value = "${azurerm_servicebus_namespace.sb.name}.servicebus.windows.net"
  }

  metadata {
    name  = "azureClientId"
    value = azurerm_user_assigned_identity.aca_identity.client_id
  }
}

# ---------------------------------------------------------------------------
# Order Processor App (subscribes via Dapr)
# ---------------------------------------------------------------------------
resource "azurerm_container_app" "order_processor" {
  name                         = "ca-order-processor"
  container_app_environment_id = azurerm_container_app_environment.env.id
  resource_group_name          = azurerm_resource_group.rg.name
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aca_identity.id]
  }

  dapr {
    app_id       = "order-processor"
    app_port     = 5001
    app_protocol = "http"
  }

  template {
    container {
      name   = "order-processor"
      image  = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
      cpu    = 0.25
      memory = "0.5Gi"
    }
    min_replicas = 1
    max_replicas = 5
  }

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Order Publisher App (publishes via Dapr)
# ---------------------------------------------------------------------------
resource "azurerm_container_app" "order_publisher" {
  name                         = "ca-order-publisher"
  container_app_environment_id = azurerm_container_app_environment.env.id
  resource_group_name          = azurerm_resource_group.rg.name
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aca_identity.id]
  }

  dapr {
    app_id       = "order-publisher"
    app_port     = 5002
    app_protocol = "http"
  }

  template {
    container {
      name   = "order-publisher"
      image  = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
      cpu    = 0.25
      memory = "0.5Gi"
    }
    min_replicas = 1
    max_replicas = 3
  }

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "container_app_environment_id" {
  value = azurerm_container_app_environment.env.id
}

output "order_processor_fqdn" {
  value = azurerm_container_app.order_processor.latest_revision_fqdn
}

output "order_publisher_fqdn" {
  value = azurerm_container_app.order_publisher.latest_revision_fqdn
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-container-apps-dapr"
  target_resource_id         = azurerm_container_app.order_processor.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

