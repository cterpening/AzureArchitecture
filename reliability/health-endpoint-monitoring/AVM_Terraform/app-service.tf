resource "azurerm_service_plan" "main" {
  name                = "asp-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = var.app_sku
  tags                = merge(local.common_tags, var.tags)
}

module "web_main" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                                     = "app-${local.name_prefix}"
  location                                 = azurerm_resource_group.main.location
  tags                                     = merge(local.common_tags, var.tags)
  enable_telemetry                         = var.enable_avm_telemetry
  parent_id                                = azurerm_resource_group.main.id
  service_plan_resource_id                 = azurerm_service_plan.main.id
  kind                                     = "webapp"
  os_type                                  = "Linux"
  https_only                               = true
  public_network_access_enabled            = true
  ftp_publish_basic_authentication_enabled = true
  scm_publish_basic_authentication_enabled = true
  client_affinity_enabled                  = false
  managed_identities                       = { system_assigned = true }
  site_config = {
    always_on               = true
    minimum_tls_version     = "1.2"
    scm_minimum_tls_version = "1.2"
    ftps_state              = "Disabled"
    health_check_path       = var.health_path
    linux_fx_version        = "NODE|24-lts"
  }
  app_settings = merge({
    APPINSIGHTS_INSTRUMENTATIONKEY        = one(azurerm_application_insights.main[*].instrumentation_key)
    APPLICATIONINSIGHTS_CONNECTION_STRING = one(azurerm_application_insights.main[*].connection_string)
    WEBSITE_RUN_FROM_PACKAGE              = "1"
  }, { WEBSITE_HEALTHCHECK_MAXPINGFAILURES = "10" })
}
