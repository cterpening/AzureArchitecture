resource "azurerm_api_management" "main" {
  count = var.enable_api_management ? 1 : 0

  name                = local.apim_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  publisher_email     = var.apim_publisher_email
  publisher_name      = var.apim_publisher_name
  sku_name            = var.apim_sku_name

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

# ---------------------------------------------------------------------------
# API definitions
# ---------------------------------------------------------------------------

resource "azurerm_api_management_api" "game_api" {
  count = var.enable_api_management ? 1 : 0

  name                = "game-api"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = azurerm_api_management.main[0].name
  revision            = "1"
  display_name        = "Game API"
  path                = "game"
  protocols           = ["https"]
  service_url         = "https://game-backend-placeholder"

  subscription_required = true
}

resource "azurerm_api_management_api" "player_api" {
  count = var.enable_api_management ? 1 : 0

  name                = "player-api"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = azurerm_api_management.main[0].name
  revision            = "1"
  display_name        = "Player API"
  path                = "player"
  protocols           = ["https"]
  service_url         = "https://player-backend-placeholder"

  subscription_required = true
}

# ---------------------------------------------------------------------------
# Rate limiting policy on all APIs
# ---------------------------------------------------------------------------

resource "azurerm_api_management_api_policy" "game_api_rate_limit" {
  count = var.enable_api_management ? 1 : 0

  api_name            = azurerm_api_management_api.game_api[0].name
  api_management_name = azurerm_api_management.main[0].name
  resource_group_name = azurerm_resource_group.main.name

  xml_content = <<-XML
    <policies>
      <inbound>
        <rate-limit-by-key calls="100" renewal-period="60"
          counter-key="@(context.Subscription.Id)" />
        <cors allow-credentials="false">
          <allowed-origins>
            <origin>*</origin>
          </allowed-origins>
          <allowed-methods>
            <method>GET</method>
            <method>POST</method>
            <method>PUT</method>
            <method>DELETE</method>
          </allowed-methods>
          <allowed-headers>
            <header>*</header>
          </allowed-headers>
        </cors>
        <base />
      </inbound>
      <backend>
        <base />
      </backend>
      <outbound>
        <base />
      </outbound>
      <on-error>
        <base />
      </on-error>
    </policies>
  XML
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "apim" {
  count = var.enable_api_management && var.enable_monitoring ? 1 : 0

  name                       = "diag-apim"
  target_resource_id         = azurerm_api_management.main[0].id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "GatewayLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
