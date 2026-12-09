terraform {
  required_version = ">= 1.11, < 2.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.58" }
  }
}
provider "azurerm" {
  features {}
}
data "azurerm_resource_group" "site" { name = var.resource_group_name }
data "azurerm_client_config" "current" {}
locals {
  group           = data.azurerm_resource_group.site.name
  location        = data.azurerm_resource_group.site.location
  subnet_segments = split("/", var.private_endpoint_subnet_id)
  vnet_id         = join("/", slice(local.subnet_segments, 0, max(0, length(local.subnet_segments) - 2)))
  tags = merge(var.tags, {
    Workload           = "WordPress-AKS"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    Environment        = var.environment
    DataClassification = var.data_classification
  })
}
resource "azurerm_mysql_flexible_server" "site" {
  name                              = "mysql-${var.name_prefix}"
  location                          = local.location
  resource_group_name               = local.group
  administrator_login               = "wpbootstrap"
  administrator_password_wo         = var.mysql_admin_password
  administrator_password_wo_version = var.mysql_admin_password_version
  version                           = "8.4"
  sku_name                          = "GP_Standard_D2ds_v4"
  storage { size_gb = 32 }
  public_network_access = "Disabled"
  backup_retention_days = var.backup_retention_days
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
resource "azurerm_private_dns_zone" "site" {
  count               = var.existing_mysql_dns_zone_id == null ? 1 : 0
  name                = "privatelink.mysql.database.azure.com"
  resource_group_name = local.group
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "site" {
  count                 = var.existing_mysql_dns_zone_id == null ? 1 : 0
  name                  = "link-${var.name_prefix}"
  resource_group_name   = local.group
  private_dns_zone_name = azurerm_private_dns_zone.site[0].name
  virtual_network_id    = local.vnet_id
  tags                  = local.tags
}
resource "azurerm_private_endpoint" "site" {
  name                = "pe-${var.name_prefix}-mysql"
  resource_group_name = local.group
  location            = local.location
  subnet_id           = var.private_endpoint_subnet_id
  private_service_connection {
    name                           = "mysql"
    private_connection_resource_id = azurerm_mysql_flexible_server.site.id
    subresource_names              = ["mysqlServer"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [var.existing_mysql_dns_zone_id == null ? azurerm_private_dns_zone.site[0].id : var.existing_mysql_dns_zone_id]
  }
  tags = local.tags
}
resource "azurerm_user_assigned_identity" "site" {
  name                = "id-${var.name_prefix}"
  location            = local.location
  resource_group_name = local.group
  tags                = local.tags
}
resource "azurerm_federated_identity_credential" "site" {
  name                = "wordpress"
  parent_id           = azurerm_user_assigned_identity.site.id
  resource_group_name = local.group
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.aks_oidc_issuer_url
  subject             = "system:serviceaccount:wordpress:wordpress"
}
resource "azurerm_role_assignment" "site" {
  for_each                         = toset(["wordpress-db-password", "wordpress-signing-secret"])
  scope                            = "${data.azurerm_resource_group.site.id}/providers/Microsoft.KeyVault/vaults/${var.vault_name}/secrets/${each.key}"
  principal_id                     = azurerm_user_assigned_identity.site.principal_id
  role_definition_name             = "Key Vault Secrets User"
  skip_service_principal_aad_check = true
}
resource "azurerm_monitor_diagnostic_setting" "site" {
  count                      = var.log_analytics_workspace_id == null ? 0 : 1
  name                       = "wordpress-mysql"
  target_resource_id         = azurerm_mysql_flexible_server.site.id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_metric { category = "AllMetrics" }
}
output "workload" {
  value = {
    mysqlHost = azurerm_mysql_flexible_server.site.fqdn
    clientId  = azurerm_user_assigned_identity.site.client_id
    tenantId  = data.azurerm_client_config.current.tenant_id
    vaultName = var.vault_name
  }
}
