# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "functions" {
  name                 = "snet-functions"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]

  delegation {
    name = "functions"
    service_delegation {
      name = "Microsoft.Web/serverFarms"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
      ]
    }
  }
}

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_queue" "work" {
  name         = "work-queue"
  namespace_id = azurerm_servicebus_namespace.main.id

  max_delivery_count  = 10
  default_message_ttl = "P7D"
}

module "plan_main" {
  source  = "Azure/avm-res-web-serverfarm/azurerm"
  version = "2.1.0"

  name                   = "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location               = azurerm_resource_group.main.location
  os_type                = "Linux"
  sku_name               = var.plan_sku
  tags                   = local.common_tags
  parent_id              = azurerm_resource_group.main.id
  worker_count           = 1
  zone_balancing_enabled = false
  enable_telemetry       = var.enable_avm_telemetry
}

module "function_main" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                       = "func-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                   = azurerm_resource_group.main.location
  storage_account_name       = azurerm_storage_account.main.name
  storage_account_access_key = azurerm_storage_account.main.primary_access_key
  https_only                 = true
  virtual_network_subnet_id  = azurerm_subnet.functions.id
  tags                       = local.common_tags
  app_settings = {
    FUNCTIONS_WORKER_RUNTIME                      = "node"
    APPINSIGHTS_INSTRUMENTATIONKEY                = one(azurerm_application_insights.main[*].instrumentation_key)
    APPLICATIONINSIGHTS_CONNECTION_STRING         = one(azurerm_application_insights.main[*].connection_string)
    ServiceBusConnection__fullyQualifiedNamespace = "${azurerm_servicebus_namespace.main.name}.servicebus.windows.net"
  }
  site_config = {
    always_on = true
    application_stack = {
      node_version = "24"
    }
  }
  managed_identities = {
    system_assigned = true
  }
  kind                                     = "functionapp"
  os_type                                  = "Linux"
  public_network_access_enabled            = true
  ftp_publish_basic_authentication_enabled = true
  parent_id                                = azurerm_resource_group.main.id
  service_plan_resource_id                 = module.plan_main.resource_id
  enable_telemetry                         = var.enable_avm_telemetry
}

resource "azurerm_role_assignment" "func_sb_receiver" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = module.function_main.system_assigned_mi_principal_id
}
