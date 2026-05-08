# Managed Identity for APIM
resource "azurerm_user_assigned_identity" "apim" {
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name                = "${local.resource_prefix}-apim-identity"

  tags = local.common_tags
}

# API Management
resource "azurerm_api_management" "main" {
  name                = local.apim_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  publisher_name      = var.apim_publisher_name
  publisher_email     = var.apim_publisher_email
  sku_name            = "${var.apim_sku_name}_1"

  # VNet integration
  virtual_network_type = "Internal"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.apim.id]
  }

  tags = local.common_tags
}

# APIM VNet Association
resource "azurerm_api_management_virtual_network_configuration" "main" {
  api_management_id = azurerm_api_management.main.id
  virtual_network_id = azurerm_virtual_network.main.id
  subnet_id         = azurerm_subnet.apim.id
}

# APIM Product for Backend APIs
resource "azurerm_api_management_product" "backend_api" {
  product_id            = "backend-api-product"
  api_management_name   = azurerm_api_management.main.name
  resource_group_name   = azurerm_resource_group.main.name
  display_name          = "Backend API Product"
  subscription_required = true
  approval_required     = false
  published             = true

  depends_on = [azurerm_api_management_virtual_network_configuration.main]
}

# APIM Logger for Application Insights
resource "azurerm_api_management_logger" "appinsights" {
  name                = "app-insights-logger"
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  resource_id         = azurerm_application_insights.main.id

  depends_on = [azurerm_api_management_virtual_network_configuration.main]
}

# APIM Diagnostic Setting
resource "azurerm_api_management_diagnostic" "main" {
  identifier              = "applicationinsights"
  resource_group_name     = azurerm_resource_group.main.name
  api_management_name     = azurerm_api_management.main.name
  api_management_logger_id = azurerm_api_management_logger.appinsights.id

  sampling_percentage       = 100
  always_log_errors         = true
  log_client_ip             = true
  verbosity                 = "verbose"
  http_correlation_protocol = "W3C"

  frontend_request {
    body_bytes = 1024
  }

  frontend_response {
    body_bytes = 1024
  }

  backend_request {
    body_bytes = 1024
  }

  backend_response {
    body_bytes = 1024
  }

  depends_on = [azurerm_api_management_virtual_network_configuration.main]
}
