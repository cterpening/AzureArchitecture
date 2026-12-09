resource "azurerm_service_plan" "main" {
  name                = "asp-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = var.app_sku
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_linux_web_app" "main" {
  name                = "app-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  service_plan_id     = azurerm_service_plan.main.id
  https_only          = true
  tags                = merge(local.common_tags, var.tags)

  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on                         = true
    health_check_path                 = var.health_path
    health_check_eviction_time_in_min = 10

    application_stack {
      node_version = "24-lts"
    }
  }

  app_settings = {
    APPINSIGHTS_INSTRUMENTATIONKEY        = one(azurerm_application_insights.main[*].instrumentation_key)
    APPLICATIONINSIGHTS_CONNECTION_STRING = one(azurerm_application_insights.main[*].connection_string)
    WEBSITE_RUN_FROM_PACKAGE              = "1"
  }
}
