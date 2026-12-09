# App Service Plan
resource "azurerm_service_plan" "main" {
  name                = local.app_service_plan_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku.size

  tags = local.common_tags
}

# App Service
resource "azurerm_linux_web_app" "main" {
  name                = local.app_service_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.main.id
  https_only          = true

  site_config {
    always_on = var.environment == "prod" ? true : false

    application_stack {
      dotnet_version = "10.0"
    }

    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 10

    ftps_state = "FtpsOnly"

    minimum_tls_version = "1.2"
  }

  app_settings = merge(
    {
      "APPINSIGHTS_INSTRUMENTATIONKEY"             = var.enable_monitoring ? azurerm_application_insights.main[0].instrumentation_key : ""
      "APPLICATIONINSIGHTS_CONNECTION_STRING"      = var.enable_monitoring ? azurerm_application_insights.main[0].connection_string : ""
      "ApplicationInsightsAgent_EXTENSION_VERSION" = "~3"
      "ASPNETCORE_ENVIRONMENT"                     = var.environment == "prod" ? "Production" : title(var.environment)
      "WEBSITE_RUN_FROM_PACKAGE"                   = "1"
    },
    var.enable_key_vault ? {
      "KeyVaultName" = azurerm_key_vault.main[0].name
    } : {}
  )

  identity {
    type = "SystemAssigned"
  }

  logs {
    detailed_error_messages = var.enable_app_service_logs
    failed_request_tracing  = var.enable_app_service_logs

    http_logs {
      file_system {
        retention_in_days = local.log_retention_days
        retention_in_mb   = 35
      }
    }

    application_logs {
      file_system_level = var.enable_app_service_logs ? "Information" : "Off"
    }
  }

  tags = local.common_tags

  depends_on = [
    azurerm_service_plan.main
  ]
}

# Deployment Slot (for blue-green deployments)
resource "azurerm_linux_web_app_slot" "staging" {
  count = var.enable_deployment_slots ? 1 : 0

  name           = var.deployment_slot_name
  app_service_id = azurerm_linux_web_app.main.id
  https_only     = true

  site_config {
    always_on = false

    application_stack {
      dotnet_version = "10.0"
    }

    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 10

    ftps_state = "FtpsOnly"

    minimum_tls_version = "1.2"
  }

  app_settings = merge(
    {
      "APPINSIGHTS_INSTRUMENTATIONKEY"             = var.enable_monitoring ? azurerm_application_insights.main[0].instrumentation_key : ""
      "APPLICATIONINSIGHTS_CONNECTION_STRING"      = var.enable_monitoring ? azurerm_application_insights.main[0].connection_string : ""
      "ApplicationInsightsAgent_EXTENSION_VERSION" = "~3"
      "ASPNETCORE_ENVIRONMENT"                     = "Staging"
      "WEBSITE_RUN_FROM_PACKAGE"                   = "1"
    },
    var.enable_key_vault ? {
      "KeyVaultName" = azurerm_key_vault.main[0].name
    } : {}
  )

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

# Auto-scaling settings
resource "azurerm_monitor_autoscale_setting" "main" {
  count = var.enable_auto_scaling ? 1 : 0

  name                = "${local.app_service_plan_name}-autoscale"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  target_resource_id  = azurerm_service_plan.main.id

  profile {
    name = "default"

    capacity {
      default = var.min_instances
      minimum = var.min_instances
      maximum = var.max_instances
    }

    rule {
      metric_trigger {
        metric_name        = "CpuPercentage"
        metric_resource_id = azurerm_service_plan.main.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "GreaterThan"
        threshold          = 70
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }

    rule {
      metric_trigger {
        metric_name        = "CpuPercentage"
        metric_resource_id = azurerm_service_plan.main.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = 30
      }

      scale_action {
        direction = "Decrease"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }
  }

  notification {
    email {
      send_to_subscription_administrator    = false
      send_to_subscription_co_administrator = false
    }
  }

  tags = local.common_tags
}