terraform {
  required_version = ">= 1.12, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "= 0.14.2"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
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
module "mysql_site" {
  source  = "Azure/avm-res-dbformysql-flexibleserver/azurerm"
  version = "0.1.9"

  name                = "mysql-${var.name_prefix}"
  location            = local.location
  tags                = local.tags
  resource_group_name = local.group
  mysql_version       = "8.4"
  storage = {
    size_gb = 32
  }
  maintenance_window = null
  high_availability = var.enable_database_ha ? {
    mode = "SameZone"
  } : null
  geo_redundant_backup_enabled      = false
  public_network_access             = "Disabled"
  administrator_login               = "wpbootstrap"
  administrator_password_wo         = var.mysql_admin_password
  administrator_password_wo_version = var.mysql_admin_password_version
  backup_retention_days             = var.backup_retention_days
  sku_name                          = "GP_Standard_D2ds_v4"
  enable_telemetry                  = false
}
resource "azurerm_mysql_flexible_database" "site" {
  name                = "wordpress"
  resource_group_name = local.group
  server_name         = module.mysql_site.resource_name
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
    private_connection_resource_id = module.mysql_site.resource_id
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
  target_resource_id         = module.mysql_site.resource_id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_metric { category = "AllMetrics" }
}
output "workload" {
  value = {
    mysqlHost = module.mysql_site.resource_fqdn
    clientId  = azurerm_user_assigned_identity.site.client_id
    tenantId  = data.azurerm_client_config.current.tenant_id
    vaultName = var.vault_name
  }
}
