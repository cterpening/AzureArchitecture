# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = var.primary_location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = local.resource_group_name
  location = var.secondary_location
  tags     = local.tags
}

resource "azurerm_service_plan" "primary" {
  name                = "asp-${var.workload}-primary-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  os_type             = "Linux"
  sku_name            = "P1v3"
  tags                = local.tags
}

module "web_primary" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                                     = "app-${var.workload}-primary-${var.environment}"
  location                                 = azurerm_resource_group.primary.location
  tags                                     = local.tags
  enable_telemetry                         = var.enable_avm_telemetry
  parent_id                                = azurerm_resource_group.primary.id
  service_plan_resource_id                 = azurerm_service_plan.primary.id
  kind                                     = "webapp"
  os_type                                  = "Linux"
  https_only                               = false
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
  }
}

resource "azurerm_service_plan" "secondary" {
  name                = "asp-${var.workload}-secondary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  os_type             = "Linux"
  sku_name            = "P1v3"
  tags                = local.tags
}

module "web_secondary" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"

  name                                     = "app-${var.workload}-secondary-${var.environment}"
  location                                 = azurerm_resource_group.secondary.location
  tags                                     = local.tags
  enable_telemetry                         = var.enable_avm_telemetry
  parent_id                                = azurerm_resource_group.secondary.id
  service_plan_resource_id                 = azurerm_service_plan.secondary.id
  kind                                     = "webapp"
  os_type                                  = "Linux"
  https_only                               = false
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
  }
}

resource "azurerm_cdn_frontdoor_profile" "main" {
  name                = "afd-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  sku_name            = "Standard_AzureFrontDoor"
  tags                = local.tags
}

resource "azurerm_cdn_frontdoor_endpoint" "main" {
  name                     = "fde-${var.workload}-${var.environment}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  tags                     = local.tags
}

resource "azurerm_cdn_frontdoor_origin_group" "main" {
  name                     = "fog-${var.workload}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id

  load_balancing {
    sample_size                 = 4
    successful_samples_required = 3
  }

  health_probe {
    path                = "/health"
    request_type        = "HEAD"
    protocol            = "Https"
    interval_in_seconds = 30
  }
}

resource "azurerm_cdn_frontdoor_origin" "primary" {
  name                           = "origin-primary"
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.main.id
  enabled                        = true
  host_name                      = module.web_primary.resource_uri
  http_port                      = 80
  https_port                     = 443
  origin_host_header             = module.web_primary.resource_uri
  priority                       = 1
  weight                         = 500
  certificate_name_check_enabled = true
}

resource "azurerm_cdn_frontdoor_origin" "secondary" {
  name                           = "origin-secondary"
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.main.id
  enabled                        = true
  host_name                      = module.web_secondary.resource_uri
  http_port                      = 80
  https_port                     = 443
  origin_host_header             = module.web_secondary.resource_uri
  priority                       = 1
  weight                         = 500
  certificate_name_check_enabled = true
}

resource "azurerm_cdn_frontdoor_route" "main" {
  name                          = "route-default"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.main.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.primary.id, azurerm_cdn_frontdoor_origin.secondary.id]
  enabled                       = true
  forwarding_protocol           = "HttpsOnly"
  https_redirect_enabled        = true
  patterns_to_match             = ["/*"]
  supported_protocols           = ["Http", "Https"]
}
