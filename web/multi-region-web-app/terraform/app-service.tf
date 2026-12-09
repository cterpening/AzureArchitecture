# Regional App Service Plans
resource "azurerm_service_plan" "regional" {
  for_each            = local.regions
  name                = "${var.resource_prefix}-${each.key}-asp-${random_string.suffix.result}"
  location            = each.value.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku
  tags                = merge(var.tags, { RegionRole = each.key })
}

# Regional Web Apps
resource "azurerm_linux_web_app" "regional" {
  for_each            = local.regions
  name                = "${var.resource_prefix}-${each.key}-app-${random_string.suffix.result}"
  location            = each.value.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.regional[each.key].id
  https_only          = true
  tags                = merge(var.tags, { RegionRole = each.key })

  site_config {
    always_on                         = var.app_service_always_on
    health_check_path                 = var.health_check_path
    health_check_eviction_time_in_min = var.health_check_path == null ? null : 10

    application_stack {
      dotnet_version = var.dotnet_version
    }
  }

  app_settings = merge({
    "ASPNETCORE_ENVIRONMENT" = local.environment
    "REGION_ROLE"            = each.key
    "KEY_VAULT_URI"          = azurerm_key_vault.regional[each.key].vault_uri
    }, var.enable_monitoring ? {
    "APPINSIGHTS_INSTRUMENTATIONKEY"             = azurerm_application_insights.regional[each.key].instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING"      = azurerm_application_insights.regional[each.key].connection_string
    "ApplicationInsightsAgent_EXTENSION_VERSION" = "~3"
  } : {})

  identity {
    type = "SystemAssigned"
  }
}

# Staging Slots (Optional)
resource "azurerm_linux_web_app_slot" "staging" {
  for_each       = var.enable_staging_slot ? local.regions : {}
  name           = "staging"
  app_service_id = azurerm_linux_web_app.regional[each.key].id
  https_only     = true
  tags           = merge(var.tags, { RegionRole = each.key, Slot = "staging" })

  site_config {
    always_on = var.app_service_always_on

    application_stack {
      dotnet_version = var.dotnet_version
    }
  }

  app_settings = merge({
    "ASPNETCORE_ENVIRONMENT" = "Staging"
    "REGION_ROLE"            = each.key
    }, var.enable_monitoring ? {
    "APPINSIGHTS_INSTRUMENTATIONKEY"             = azurerm_application_insights.regional[each.key].instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING"      = azurerm_application_insights.regional[each.key].connection_string
    "ApplicationInsightsAgent_EXTENSION_VERSION" = "~3"
  } : {})
}
