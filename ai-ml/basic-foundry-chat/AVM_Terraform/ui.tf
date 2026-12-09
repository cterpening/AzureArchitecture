resource "azurerm_service_plan" "ui" {
  count               = var.ui == null ? 0 : 1
  name                = "${var.prefix}-plan"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = local.tags
}

resource "azurerm_linux_web_app" "ui" {
  count                                          = var.ui == null ? 0 : 1
  name                                           = "${var.prefix}-chat"
  resource_group_name                            = azurerm_resource_group.main.name
  location                                       = var.location
  service_plan_id                                = azurerm_service_plan.ui[0].id
  https_only                                     = true
  key_vault_reference_identity_id                = azurerm_user_assigned_identity.ui.id
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  tags                                           = local.tags
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.ui.id]
  }
  site_config {
    always_on                                     = true
    minimum_tls_version                           = "1.2"
    ftps_state                                    = "Disabled"
    container_registry_use_managed_identity       = true
    container_registry_managed_identity_client_id = azurerm_user_assigned_identity.ui.client_id
    application_stack {
      docker_registry_url = "https://${azurerm_container_registry.images.login_server}"
      docker_image_name   = "chat-ui:${var.ui.image_tag}"
    }
  }
  auth_settings_v2 {
    auth_enabled           = true
    require_authentication = true
    require_https          = true
    default_provider       = "azureactivedirectory"
    unauthenticated_action = "RedirectToLoginPage"
    active_directory_v2 {
      client_id                  = var.ui.client_id
      tenant_auth_endpoint       = "https://login.microsoftonline.com/${data.azurerm_client_config.current.tenant_id}/v2.0"
      client_secret_setting_name = "ENTRA_LOGIN_SECRET"
      allowed_audiences          = [var.ui.client_id]
    }
    login {}
  }
  app_settings = {
    AZURE_CLIENT_ID          = azurerm_user_assigned_identity.ui.client_id
    FOUNDRY_PROJECT_ENDPOINT = local.project_endpoint
    FOUNDRY_AGENT_NAME       = "grounded-chat"
    ENTRA_LOGIN_SECRET       = "@Microsoft.KeyVault(SecretUri=${var.ui.secret_uri})"
    WEBSITES_PORT            = "8000"
  }
  depends_on = [azurerm_role_assignment.ui_pull, azurerm_role_assignment.invoke]
}
