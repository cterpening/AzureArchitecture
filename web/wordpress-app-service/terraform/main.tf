terraform {
  required_version = ">= 1.11, < 2.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.58" }
  }
}
provider "azurerm" {
  features {}
}
data "azurerm_resource_group" "site" {
  name = var.resource_group_name
}
locals {
  name     = var.name_prefix
  location = data.azurerm_resource_group.site.location
  group    = data.azurerm_resource_group.site.name
  tags = merge(var.tags, {
    ManagedBy          = "Terraform"
    Workload           = "WordPress"
    Environment        = var.environment
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  })
  vault_id = "${data.azurerm_resource_group.site.id}/providers/Microsoft.KeyVault/vaults/${var.bootstrap_vault_name}"
}
resource "azurerm_virtual_network" "site" {
  name                = "vnet-${local.name}"
  address_space       = [var.network_cidr]
  location            = local.location
  resource_group_name = local.group
  tags                = local.tags
}
resource "azurerm_subnet" "app" {
  name                 = "app-integration"
  resource_group_name  = local.group
  virtual_network_name = azurerm_virtual_network.site.name
  address_prefixes     = [cidrsubnet(var.network_cidr, 1, 0)]
  delegation {
    name = "app-service"
    service_delegation {
      name    = "Microsoft.Web/serverFarms"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}
resource "azurerm_subnet" "private" {
  name                 = "private-endpoints"
  resource_group_name  = local.group
  virtual_network_name = azurerm_virtual_network.site.name
  address_prefixes     = [cidrsubnet(var.network_cidr, 1, 1)]
}
resource "azurerm_mysql_flexible_server" "site" {
  name                              = "mysql-${local.name}"
  location                          = local.location
  resource_group_name               = local.group
  administrator_login               = "wpbootstrap"
  administrator_password_wo         = var.mysql_admin_password
  administrator_password_wo_version = var.mysql_admin_password_version
  sku_name                          = "GP_Standard_D2ds_v4"
  version                           = "8.4"
  backup_retention_days             = var.backup_retention_days
  public_network_access             = "Disabled"
  storage { size_gb = 32 }
  dynamic "high_availability" {
    for_each = var.enable_database_ha ? [1] : []
    content { mode = "SameZone" }
  }
  tags = local.tags
}
resource "azurerm_mysql_flexible_database" "site" {
  name                = "wordpress"
  resource_group_name = local.group
  server_name         = azurerm_mysql_flexible_server.site.name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}
resource "azurerm_user_assigned_identity" "site" {
  name                = "id-${local.name}"
  resource_group_name = local.group
  location            = local.location
  tags                = local.tags
}
resource "azurerm_role_assignment" "bootstrap" {
  for_each                         = toset(["wordpress-db-password", "wordpress-admin-password"])
  scope                            = "${local.vault_id}/secrets/${each.key}"
  role_definition_name             = "Key Vault Secrets User"
  principal_id                     = azurerm_user_assigned_identity.site.principal_id
  skip_service_principal_aad_check = true
}
resource "azurerm_service_plan" "site" {
  name                = "asp-${local.name}"
  resource_group_name = local.group
  location            = local.location
  os_type             = "Linux"
  sku_name            = "P1v3"
  worker_count        = var.worker_count
  tags                = local.tags
}
resource "azurerm_linux_web_app" "site" {
  name                                           = "app-${local.name}"
  resource_group_name                            = local.group
  location                                       = local.location
  service_plan_id                                = azurerm_service_plan.site.id
  enabled                                        = var.site_enabled
  https_only                                     = true
  public_network_access_enabled                  = false
  virtual_network_subnet_id                      = azurerm_subnet.app.id
  key_vault_reference_identity_id                = azurerm_user_assigned_identity.site.id
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.site.id]
  }
  site_config {
    vnet_route_all_enabled = var.route_all_traffic_via_vnet
    always_on              = true
    ftps_state             = "Disabled"
    minimum_tls_version    = "1.2"
    application_stack {
      docker_registry_url = "https://mcr.microsoft.com"
      docker_image_name   = "appsvc/wordpress-debian-php:${var.image_tag}"
    }
  }
  app_settings = merge(jsondecode(file("${path.module}/../wordpress-settings.json")), {
    DATABASE_HOST            = azurerm_mysql_flexible_server.site.fqdn
    DATABASE_PASSWORD        = "@Microsoft.KeyVault(VaultName=${var.bootstrap_vault_name};SecretName=wordpress-db-password)"
    WORDPRESS_ADMIN_PASSWORD = "@Microsoft.KeyVault(VaultName=${var.bootstrap_vault_name};SecretName=wordpress-admin-password)"
    WORDPRESS_ADMIN_EMAIL    = var.admin_email
    WORDPRESS_ADMIN_USER     = var.admin_user
    }, var.enable_front_door ? {
    AFD_ENABLED  = "true"
    AFD_ENDPOINT = azurerm_cdn_frontdoor_endpoint.site[0].host_name
  } : {})
  tags       = local.tags
  depends_on = [azurerm_role_assignment.bootstrap, azurerm_mysql_flexible_database.site]
}
locals {
  private_links = {
    mysql = { zone = "privatelink.mysql.database.azure.com", target = azurerm_mysql_flexible_server.site.id, group = "mysqlServer" }
    app   = { zone = "privatelink.azurewebsites.net", target = azurerm_linux_web_app.site.id, group = "sites" }
  }
}
resource "azurerm_private_dns_zone" "site" {
  for_each            = local.private_links
  name                = each.value.zone
  resource_group_name = local.group
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "site" {
  for_each              = local.private_links
  name                  = "link-${local.name}"
  resource_group_name   = local.group
  private_dns_zone_name = azurerm_private_dns_zone.site[each.key].name
  virtual_network_id    = azurerm_virtual_network.site.id
  tags                  = local.tags
}
resource "azurerm_private_endpoint" "site" {
  for_each            = local.private_links
  name                = "pe-${local.name}-${each.key}"
  resource_group_name = local.group
  location            = local.location
  subnet_id           = azurerm_subnet.private.id
  tags                = local.tags
  private_service_connection {
    name                           = each.key
    private_connection_resource_id = each.value.target
    is_manual_connection           = false
    subresource_names              = [each.value.group]
  }
  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.site[each.key].id]
  }
}
output "app_hostname" { value = azurerm_linux_web_app.site.default_hostname }
output "mysql_hostname" { value = azurerm_mysql_flexible_server.site.fqdn }
output "edge_hostname" { value = try(azurerm_cdn_frontdoor_endpoint.site[0].host_name, null) }

resource "azurerm_monitor_diagnostic_setting" "site" {
  count                      = var.log_analytics_workspace_id == null ? 0 : 1
  name                       = "wordpress-site"
  target_resource_id         = azurerm_linux_web_app.site.id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_log { category = "AppServiceHTTPLogs" }
  enabled_log { category = "AppServiceConsoleLogs" }
}
