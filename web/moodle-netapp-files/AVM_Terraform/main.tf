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

locals {
  tags = merge({
    Environment        = "dev"
    Workload           = "Moodle"
    ManagedBy          = "Terraform"
    Owner              = "unassigned"
    CostCenter         = "unassigned"
    DataClassification = "Unclassified"
  }, var.tags)
  group    = var.resource_group_name
  location = data.azurerm_resource_group.site.location
  settings = {
    nfs_source          = "${one(azurerm_netapp_volume.data.mount_ip_addresses)}:/${azurerm_netapp_volume.data.volume_path}"
    database_host       = azurerm_mysql_flexible_server.site.fqdn
    identity_client_id  = var.identity_client_id
    database_secret_uri = var.database_secret_uri
    wwwroot             = var.wwwroot
    app_image_id        = var.app_image_id
  }
}
module "netapp_site" {
  source  = "Azure/avm-res-netapp-netappaccount/azurerm"
  version = "0.4.0"

  name                              = "anf-${var.name_prefix}"
  location                          = local.netapp_site_location
  tags                              = local.netapp_site_tags
  resource_group_name               = local.group
  inherit_tags_from_parent_resource = false
  enable_telemetry                  = false
}

locals {
  netapp_site_tags = tomap(local.tags)
}

locals {
  netapp_site_location = local.location
}
resource "azurerm_netapp_pool" "site" {
  name                = "standard"
  location            = local.location
  account_name        = module.netapp_site.name
  resource_group_name = local.group
  service_level       = "Standard"
  size_in_tb          = 4
  tags                = local.tags
}
resource "azurerm_netapp_volume" "data" {
  name                = "moodledata"
  volume_path         = "moodledata"
  account_name        = module.netapp_site.name
  pool_name           = azurerm_netapp_pool.site.name
  resource_group_name = local.group
  location            = local.location
  subnet_id           = var.netapp_subnet_id
  service_level       = "Standard"
  protocols           = ["NFSv4.1"]
  network_features    = "Standard"
  storage_quota_in_gb = 100
  tags                = local.tags
  dynamic "export_policy_rule" {
    for_each = var.bootstrap_host_cidr[*]
    content {
      rule_index          = 1
      allowed_clients     = [export_policy_rule.value]
      protocol            = ["NFSv4.1"]
      unix_read_write     = true
      root_access_enabled = true
    }
  }
  export_policy_rule {
    rule_index          = var.bootstrap_host_cidr == null ? 1 : 2
    allowed_clients     = [var.web_subnet_cidr]
    protocol            = ["NFSv4.1"]
    unix_read_write     = true
    root_access_enabled = false
  }
}
resource "azurerm_mysql_flexible_server" "site" {
  name                              = "mysql-${var.name_prefix}"
  resource_group_name               = local.group
  location                          = local.location
  administrator_login               = "moodlebootstrap"
  administrator_password_wo         = var.mysql_admin_password
  administrator_password_wo_version = var.mysql_admin_password_version
  version                           = "8.4"
  sku_name                          = "GP_Standard_D2ds_v4"
  storage { size_gb = 32 }
  backup_retention_days = 7
  delegated_subnet_id   = var.mysql_subnet_id
  private_dns_zone_id   = var.mysql_private_dns_zone_id
  public_network_access = "Disabled"
  tags                  = local.tags
}
resource "azurerm_mysql_flexible_database" "site" {
  name                = "moodle"
  resource_group_name = local.group
  server_name         = azurerm_mysql_flexible_server.site.name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}
resource "azurerm_monitor_diagnostic_setting" "mysql_metrics" {
  count                      = var.log_analytics_workspace_id == null ? 0 : 1
  name                       = "moodle-mysql-metrics"
  target_resource_id         = azurerm_mysql_flexible_server.site.id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  enabled_metric { category = "AllMetrics" }
}
resource "azurerm_linux_virtual_machine_scale_set" "web" {
  name                 = "vmss-${var.name_prefix}"
  computer_name_prefix = var.name_prefix
  resource_group_name  = local.group
  location             = local.location
  sku                  = "Standard_D2s_v5"
  instances            = 2
  admin_username       = var.admin_username
  admin_ssh_key {
    username   = var.admin_username
    public_key = var.admin_ssh_public_key
  }
  source_image_id        = var.gallery_image_version_id
  upgrade_mode           = "Manual"
  overprovision          = false
  single_placement_group = false
  custom_data            = base64encode(replace(file("${path.module}/../bootstrap.sh"), "__SETTINGS_B64__", base64encode(jsonencode(local.settings))))
  identity {
    type         = "UserAssigned"
    identity_ids = [var.identity_id]
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  network_interface {
    name    = "web"
    primary = true
    ip_configuration {
      name                                         = "private"
      primary                                      = true
      subnet_id                                    = var.web_subnet_id
      application_gateway_backend_address_pool_ids = [var.gateway_backend_pool_id]
    }
  }
  tags       = local.tags
  depends_on = [azurerm_mysql_flexible_database.site]
}
output "mount_source" { value = local.settings.nfs_source }
output "mysql_host" { value = local.settings.database_host }
output "scale_set" { value = azurerm_linux_virtual_machine_scale_set.web.name }
