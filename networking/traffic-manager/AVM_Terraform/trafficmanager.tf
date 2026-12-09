###############################################################################
# Primary App Service (eastus2)
###############################################################################
resource "azurerm_service_plan" "primary" {
  name                = local.primary_plan_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = local.tags
}

resource "azurerm_linux_web_app" "primary" {
  name                = local.primary_app_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.primary.id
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
resource "azurerm_service_plan" "secondary" {
  name                = local.secondary_plan_name
  location            = var.secondary_location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = local.tags
}

resource "azurerm_linux_web_app" "secondary" {
  name                = local.secondary_app_name
  location            = var.secondary_location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.secondary.id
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
    ttl           = 30
  }
  monitor_config = {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 30
    timeout_in_seconds           = 9
    tolerated_number_of_failures = 3
  }
  traffic_routing_method = var.routing_method
  enable_telemetry       = false
}

###############################################################################
# Traffic Manager Endpoints
###############################################################################
resource "azurerm_traffic_manager_azure_endpoint" "primary" {
  name               = "ep-primary"
  profile_id         = module.profile_main.resource_id
  target_resource_id = azurerm_linux_web_app.primary.id
  priority           = 1
  weight             = 100
}

resource "azurerm_traffic_manager_azure_endpoint" "secondary" {
  name               = "ep-secondary"
  profile_id         = module.profile_main.resource_id
  target_resource_id = azurerm_linux_web_app.secondary.id
  priority           = 2
  weight             = 100
}
