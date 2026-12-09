# App Service Plan
resource "azurerm_service_plan" "main" {
  name                = "${var.resource_prefix}-asp-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku

  tags = var.tags
}

# App Service
resource "azurerm_linux_web_app" "main" {
  name                = "${var.resource_prefix}-app-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.main.id
  https_only          = true

  site_config {
    always_on = var.app_service_always_on

    application_stack {
      dotnet_version = var.dotnet_version
    }

    health_check_path                 = var.health_check_path
    health_check_eviction_time_in_min = var.health_check_path == null ? null : 10
  }

  dynamic "connection_string" {
    for_each = var.production_sql_secret_uri[*]
    content {
      name  = "DefaultConnection"
      type  = "SQLAzure"
      value = "@Microsoft.KeyVault(SecretUri=${connection_string.value})"
    }
  }

  dynamic "sticky_settings" {
    for_each = var.production_sql_secret_uri != null || (var.enable_staging_slot && var.staging_sql_secret_uri != null) ? [1] : []
    content {
      connection_string_names = ["DefaultConnection"]
    }
  }

  app_settings = merge(
    { ASPNETCORE_ENVIRONMENT = local.environment },
    local.application_insights_app_settings,
  )

  identity {
    type = "SystemAssigned"
  }

  tags = var.tags
}

# App Service Deployment Slot (Staging)
resource "azurerm_linux_web_app_slot" "staging" {
  count          = var.enable_staging_slot ? 1 : 0
  name           = "staging"
  app_service_id = azurerm_linux_web_app.main.id
  https_only     = true

  site_config {
    always_on = var.app_service_always_on

    application_stack {
      dotnet_version = var.dotnet_version
    }
  }

  dynamic "connection_string" {
    for_each = var.staging_sql_secret_uri[*]
    content {
      name  = "DefaultConnection"
      type  = "SQLAzure"
      value = "@Microsoft.KeyVault(SecretUri=${connection_string.value})"
    }
  }

  app_settings = merge(
    { ASPNETCORE_ENVIRONMENT = "Staging" },
    local.application_insights_app_settings,
  )

  identity {
    type = "SystemAssigned"
  }

  tags = var.tags
}
