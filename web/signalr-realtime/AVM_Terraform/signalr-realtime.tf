# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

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

resource "azurerm_signalr_service" "main" {
  name                = "sigr-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  sku {
    name     = "Standard_S1"
    capacity = 1
  }

  service_mode = "Default"

  cors {
    allowed_origins = ["*"]
  }

  connectivity_logs_enabled = true
  messaging_logs_enabled    = true

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_service_plan" "main" {
  name                = "asp-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = local.common_tags
}

module "site_main" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                                     = "app-${var.project_name}-${local.resource_suffix}"
  location                                 = azurerm_resource_group.main.location
  tags                                     = local.common_tags
  parent_id                                = azurerm_resource_group.main.id
  managed_identities                       = { system_assigned = true }
  kind                                     = "webapp"
  os_type                                  = "Linux"
  service_plan_resource_id                 = azurerm_service_plan.main.id
  public_network_access_enabled            = true
  https_only                               = true
  ftp_publish_basic_authentication_enabled = true
  scm_publish_basic_authentication_enabled = true
  client_affinity_enabled                  = false
  app_settings                             = local.site_main_app_settings
  site_config = {
    linux_fx_version    = "NODE|24-lts"
    always_on           = true
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
  }
  enable_telemetry = false
}

locals {
  site_main_app_settings = {
    "Azure__SignalR__ConnectionString"      = azurerm_signalr_service.main.primary_connection_string
    "APPINSIGHTS_INSTRUMENTATIONKEY"        = one(azurerm_application_insights.main[*].instrumentation_key)
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = one(azurerm_application_insights.main[*].connection_string)
  }
}
