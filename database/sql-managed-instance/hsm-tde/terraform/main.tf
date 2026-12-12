terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
  }
}
provider "azurerm" {
  features {}
}
provider "azapi" { disable_default_output = true }

variable "release" {
  type        = bool
  default     = false
  description = "Release the two managed instances and failover group after HSM activation, private networking and key grants."
}
variable "settings" {
  type = object({
    resource_group    = string, hsm_group = string, hsm = string, key_name = string, versions = set(string)
    bootstrap_version = string, active_version = string, failover_group = string, workspace_id = string
    entra_admin_name  = string, entra_admin_id = string
    primary           = object({ name = string, location = string, sql_subnet_id = string, pe_subnet_id = string, dns_zone_id = string })
    secondary         = object({ name = string, location = string, sql_subnet_id = string, pe_subnet_id = string, dns_zone_id = string })
  })
  validation {
    condition     = contains(var.settings.versions, var.settings.active_version) && contains(var.settings.versions, var.settings.bootstrap_version) && alltrue([for version in var.settings.versions : can(regex("^[0-9a-f]{32}$", version))]) && can(regex("^[A-Za-z0-9-]{1,127}$", var.settings.key_name))
    error_message = "Register the bootstrap and active versions of the same Managed HSM key and retain all earlier recovery versions."
  }
  validation {
    condition     = lower(var.settings.primary.name) != lower(var.settings.secondary.name) && lower(var.settings.primary.location) != lower(var.settings.secondary.location) && lower(var.settings.primary.dns_zone_id) != lower(var.settings.secondary.dns_zone_id) && length(toset([for subnet in [var.settings.primary.sql_subnet_id, var.settings.primary.pe_subnet_id, var.settings.secondary.sql_subnet_id, var.settings.secondary.pe_subnet_id] : lower(subnet)])) == 4 && alltrue([for site in [var.settings.primary, var.settings.secondary] : endswith(lower(site.dns_zone_id), "/privatednszones/privatelink.managedhsm.azure.net")])
    error_message = "Choose two regions, four distinct SQL and endpoint subnets, and separate regional private DNS zones for Managed HSM."
  }
}
data "azurerm_client_config" "current" {}
data "azurerm_resource_group" "sql" { name = var.settings.resource_group }
locals {
  sites = { primary = var.settings.primary, secondary = var.settings.secondary }
  tags = {
    Environment = "prod", Workload = "sql-managed-instance-tde", ManagedBy = "Terraform"
    Owner       = "database-team", CostCenter = "data-platform", DataClassification = "Confidential"
  }
  hsm_id     = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${var.settings.hsm_group}/providers/Microsoft.KeyVault/managedHSMs/${var.settings.hsm}"
  key_uri    = "https://${var.settings.hsm}.managedhsm.azure.net/keys/${var.settings.key_name}"
  key_prefix = "${var.settings.hsm}_${var.settings.key_name}_"
  mi_body = { for key, site in local.sites : key => {
    sku = { name = "BC_Gen5", tier = "BusinessCritical", family = "Gen5", capacity = 8 }
    properties = {
      subnetId                      = site.sql_subnet_id, zoneRedundant = true, publicDataEndpointEnabled = false
      vCores                        = 8, storageSizeInGB = 256, licenseType = "LicenseIncluded"
      primaryUserAssignedIdentityId = azurerm_user_assigned_identity.sql[key].id
      keyId                         = "${local.key_uri}/${var.settings.active_version}"
      administrators = {
        administratorType = "ActiveDirectory", principalType = "Group", login = var.settings.entra_admin_name
        sid               = var.settings.entra_admin_id, tenantId = data.azurerm_client_config.current.tenant_id, azureADOnlyAuthentication = true
      }
    }
  } }
}
resource "azurerm_user_assigned_identity" "sql" {
  for_each            = local.sites
  name                = "${each.value.name}-tde"
  location            = each.value.location
  resource_group_name = var.settings.resource_group
  tags                = local.tags
}
resource "azurerm_private_endpoint" "hsm" {
  for_each            = local.sites
  name                = "${each.value.name}-hsm-pe"
  location            = each.value.location
  resource_group_name = var.settings.resource_group
  subnet_id           = each.value.pe_subnet_id
  tags                = local.tags
  private_service_connection {
    name                           = "managedhsm"
    is_manual_connection           = false
    private_connection_resource_id = local.hsm_id
    subresource_names              = ["managedhsm"]
  }
  private_dns_zone_group {
    name                 = "regional"
    private_dns_zone_ids = [each.value.dns_zone_id]
  }
}
resource "azurerm_monitor_diagnostic_setting" "hsm" {
  name                       = "sql-tde-audit"
  target_resource_id         = local.hsm_id
  log_analytics_workspace_id = var.settings.workspace_id
  enabled_log { category = "AuditEvent" }
}
resource "azapi_resource" "primary" {
  count     = var.release ? 1 : 0
  type      = "Microsoft.Sql/managedInstances@2025-01-01"
  name      = var.settings.primary.name
  parent_id = data.azurerm_resource_group.sql.id
  location  = var.settings.primary.location
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.sql["primary"].id]
  }
  tags       = local.tags
  body       = local.mi_body.primary
  depends_on = [azurerm_private_endpoint.hsm]
  lifecycle { prevent_destroy = true }
}
resource "azapi_resource" "secondary" {
  count     = var.release ? 1 : 0
  type      = "Microsoft.Sql/managedInstances@2025-01-01"
  name      = var.settings.secondary.name
  parent_id = data.azurerm_resource_group.sql.id
  location  = var.settings.secondary.location
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.sql["secondary"].id]
  }
  tags = local.tags
  body = merge(local.mi_body.secondary, { properties = merge(local.mi_body.secondary.properties, { dnsZonePartner = azapi_resource.primary[0].id }) })
  lifecycle { prevent_destroy = true }
}
locals {
  mi_ids        = var.release ? { primary = azapi_resource.primary[0].id, secondary = azapi_resource.secondary[0].id } : {}
  registrations = { for pair in setproduct(keys(local.mi_ids), var.settings.versions) : "${pair[0]}-${pair[1]}" => { site = pair[0], version = pair[1] } }
}
resource "azapi_resource" "key" {
  for_each  = local.registrations
  type      = "Microsoft.Sql/managedInstances/keys@2025-01-01"
  parent_id = local.mi_ids[each.value.site]
  name      = "${local.key_prefix}${each.value.version}"
  body      = { properties = { serverKeyType = "AzureKeyVault", uri = "${local.key_uri}/${each.value.version}" } }
  lifecycle { prevent_destroy = true }
}
resource "azapi_resource" "protector" {
  for_each   = local.mi_ids
  type       = "Microsoft.Sql/managedInstances/encryptionProtector@2025-01-01"
  parent_id  = each.value
  name       = "current"
  body       = { properties = { serverKeyType = "AzureKeyVault", serverKeyName = "${local.key_prefix}${var.settings.active_version}", autoRotationEnabled = false } }
  depends_on = [azapi_resource.key]
}
resource "azurerm_mssql_managed_instance_failover_group" "pair" {
  location                    = var.settings.primary.location
  count                       = var.release ? 1 : 0
  name                        = var.settings.failover_group
  managed_instance_id         = azapi_resource.primary[0].id
  partner_managed_instance_id = azapi_resource.secondary[0].id
  read_write_endpoint_failover_policy { mode = "Manual" }
  depends_on = [azapi_resource.protector]
}
output "hsm_principals" { value = { for key, identity in azurerm_user_assigned_identity.sql : key => identity.principal_id } }
output "regional_protectors" { value = { for key, protector in azapi_resource.protector : key => protector.id } }
