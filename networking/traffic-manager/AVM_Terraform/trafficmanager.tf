###############################################################################
# Primary App Service (eastus2)
###############################################################################
moved {
  from = azurerm_service_plan.primary
  to   = azurerm_service_plan.primary[0]
}

resource "azurerm_service_plan" "primary" {
  count               = var.gateway_origins == null ? 1 : 0
  name                = local.primary_plan_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku
  tags                = local.tags
}

moved {
  from = azurerm_linux_web_app.primary
  to   = azurerm_linux_web_app.primary[0]
}

resource "azurerm_linux_web_app" "primary" {
  count               = var.gateway_origins == null ? 1 : 0
  name                = local.primary_app_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.primary[0].id
  https_only          = true
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on = true
  }
}

###############################################################################
# Secondary App Service (westus2)
###############################################################################
moved {
  from = azurerm_service_plan.secondary
  to   = azurerm_service_plan.secondary[0]
}

resource "azurerm_service_plan" "secondary" {
  count               = var.gateway_origins == null ? 1 : 0
  name                = local.secondary_plan_name
  location            = var.secondary_location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku
  tags                = local.tags
}

moved {
  from = azurerm_linux_web_app.secondary
  to   = azurerm_linux_web_app.secondary[0]
}

resource "azurerm_linux_web_app" "secondary" {
  count               = var.gateway_origins == null ? 1 : 0
  name                = local.secondary_app_name
  location            = var.secondary_location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.secondary[0].id
  https_only          = true
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on = true
  }
}

###############################################################################
# Traffic Manager Profile
###############################################################################
module "profile_main" {
  source  = "Azure/avm-res-network-trafficmanagerprofile/azurerm"
  version = "0.2.0"

  name                = var.profile_name
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  dns_config = {
    relative_name = var.profile_name
    ttl           = var.gateway_origins == null ? 30 : var.gateway_origins.dns_ttl
  }
  monitor_config = {
    protocol                     = "HTTPS"
    port                         = var.gateway_origins == null ? 443 : var.gateway_origins.probe_port
    path                         = var.gateway_origins == null ? "/health" : var.gateway_origins.probe_path
    interval_in_seconds          = 30
    timeout_in_seconds           = 9
    tolerated_number_of_failures = 3
  }
  traffic_routing_method = var.gateway_origins == null ? var.routing_method : "Priority"
  enable_telemetry       = false
}

###############################################################################
# Traffic Manager Endpoints
###############################################################################
resource "azurerm_traffic_manager_azure_endpoint" "primary" {
  name               = "ep-primary"
  profile_id         = module.profile_main.resource_id
  target_resource_id = var.gateway_origins == null ? azurerm_linux_web_app.primary[0].id : var.gateway_origins.primary_public_ip_id
  priority           = 1
  weight             = 100

  dynamic "custom_header" {
    for_each = var.gateway_origins[*]
    content {
      name  = "Host"
      value = custom_header.value.listener_host
    }
  }
}

resource "azurerm_traffic_manager_azure_endpoint" "secondary" {
  name               = "ep-secondary"
  profile_id         = module.profile_main.resource_id
  target_resource_id = var.gateway_origins == null ? azurerm_linux_web_app.secondary[0].id : var.gateway_origins.secondary_public_ip_id
  priority           = 2
  weight             = 100

  dynamic "custom_header" {
    for_each = var.gateway_origins[*]
    content {
      name  = "Host"
      value = custom_header.value.listener_host
    }
  }
}
