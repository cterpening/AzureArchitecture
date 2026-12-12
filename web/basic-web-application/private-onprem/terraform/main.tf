terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{4,14}$", var.name))
    error_message = "Choose a globally unique lowercase alphanumeric prefix of 5-15 characters."
  }
}
variable "location" { type = string }
variable "hub" {
  description = "Existing gateway-transit VNet with Azure Firewall, its policy, and the inbound Azure DNS Private Resolver endpoint."
  type = object({
    resource_group      = string
    vnet_name           = string
    firewall_ip         = string
    firewall_policy_id  = string
    resolver_ip         = string
    rule_group_priority = number
  })
  validation {
    condition     = can(cidrhost("${var.hub.firewall_ip}/32", 0)) && can(cidrhost("${var.hub.resolver_ip}/32", 0)) && var.hub.firewall_ip != var.hub.resolver_ip && var.hub.rule_group_priority >= 100 && var.hub.rule_group_priority <= 65000
    error_message = "Provide separate IPv4 firewall and resolver addresses and an available firewall policy priority."
  }
}
variable "existing_zone_group" {
  description = "Optional resource group containing all four existing zones already linked to the resolver hub."
  type        = string
  default     = null
}
variable "onprem_cidr" {
  type = string
  validation {
    condition     = can(cidrnetmask(var.onprem_cidr)) && !endswith(var.onprem_cidr, "/0")
    error_message = "Specify the on-premises user network prefix."
  }
}
variable "sql_admin" { type = object({ login = string, object_id = string }) }
variable "tags" {
  type    = map(string)
  default = {}
}
data "azurerm_client_config" "main" {}
data "azurerm_virtual_network" "hub" {
  name                = var.hub.vnet_name
  resource_group_name = var.hub.resource_group
}
locals {
  tags = merge({
    Environment = "dev", Workload = "private-multitenant-web", ManagedBy = "Terraform"
    Owner       = "platform-team", CostCenter = "unassigned", DataClassification = "Internal"
  }, var.tags)
  spokes         = { app = "10.90.0.0/24", endpoints = "10.91.0.0/24" }
  integration    = "10.90.0.0/26"
  data_subnet    = "10.91.0.0/25"
  ingress_subnet = "10.91.0.128/26"
}
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}-private-web"
  location = var.location
  tags     = local.tags
}
resource "azurerm_virtual_network" "spoke" {
  for_each            = local.spokes
  name                = "vnet-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  address_space       = [each.value]
  tags                = local.tags
}
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  for_each                  = azurerm_virtual_network.spoke
  name                      = "to-${each.value.name}"
  resource_group_name       = var.hub.resource_group
  virtual_network_name      = var.hub.vnet_name
  remote_virtual_network_id = each.value.id
  allow_gateway_transit     = true
  allow_forwarded_traffic   = true
}
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  for_each                  = azurerm_virtual_network.spoke
  name                      = "to-hub"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = each.value.name
  remote_virtual_network_id = data.azurerm_virtual_network.hub.id
  use_remote_gateways       = true
  allow_forwarded_traffic   = true
  depends_on                = [azurerm_virtual_network_peering.hub_to_spoke]
}
resource "azurerm_subnet" "integration" {
  name                 = "app-integration"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.spoke["app"].name
  address_prefixes     = [local.integration]
  delegation {
    name = "appservice"
    service_delegation {
      name    = "Microsoft.Web/serverFarms"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}
resource "azurerm_subnet" "endpoints" {
  for_each                          = { data = local.data_subnet, ingress = local.ingress_subnet }
  name                              = "pe-${each.key}"
  resource_group_name               = azurerm_resource_group.main.name
  virtual_network_name              = azurerm_virtual_network.spoke["endpoints"].name
  address_prefixes                  = [each.value]
  private_endpoint_network_policies = "Enabled"
}
resource "azurerm_route_table" "integration" {
  name                = "rt-${var.name}-private-data"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  route {
    name                   = "inspect-private-data"
    address_prefix         = local.data_subnet
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = var.hub.firewall_ip
  }
  tags = local.tags
}
resource "azurerm_subnet_route_table_association" "integration" {
  subnet_id      = azurerm_subnet.integration.id
  route_table_id = azurerm_route_table.integration.id
}
resource "azurerm_network_security_group" "endpoints" {
  for_each            = { ingress = { source = var.onprem_cidr, ports = ["443"] }, data = { source = "${var.hub.firewall_ip}/32", ports = ["443", "1433"] } }
  name                = "nsg-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  security_rule {
    name                       = "allow-authorized-source"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = each.value.source
    source_port_range          = "*"
    destination_address_prefix = each.key == "ingress" ? local.ingress_subnet : local.data_subnet
    destination_port_ranges    = each.value.ports
  }
  security_rule {
    name                       = "deny-other-inbound"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "*"
  }
  tags = local.tags
}
resource "azurerm_subnet_network_security_group_association" "endpoints" {
  for_each                  = azurerm_subnet.endpoints
  subnet_id                 = each.value.id
  network_security_group_id = azurerm_network_security_group.endpoints[each.key].id
}
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.name}-private"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_service_plan" "app" {
  name                = "plan-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "P1v3"
  tags                = local.tags
}
resource "azurerm_linux_web_app" "main" {
  name                                           = "app-${var.name}"
  location                                       = var.location
  resource_group_name                            = azurerm_resource_group.main.name
  service_plan_id                                = azurerm_service_plan.app.id
  virtual_network_subnet_id                      = azurerm_subnet.integration.id
  public_network_access_enabled                  = false
  https_only                                     = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  identity { type = "SystemAssigned" }
  site_config {
    always_on              = true
    ftps_state             = "Disabled"
    minimum_tls_version    = "1.2"
    vnet_route_all_enabled = true
    application_stack { node_version = "24-lts" }
    app_command_line = "printf '%s' \"$APP_SOURCE_B64\" | base64 -d >/tmp/private-app.cjs && exec node /tmp/private-app.cjs"
  }
  app_settings = {
    APP_SOURCE_B64     = filebase64("${path.module}/../app.cjs")
    WEBSITE_DNS_SERVER = "168.63.129.16"
    BLOB_HOST          = "${azurerm_storage_account.data.name}.blob.core.windows.net"
    VAULT_HOST         = "${azurerm_key_vault.data.name}.vault.azure.net"
  }
  tags = local.tags
}
resource "azurerm_mssql_server" "data" {
  name                          = "sql-${var.name}"
  location                      = var.location
  resource_group_name           = azurerm_resource_group.main.name
  version                       = "12.0"
  minimum_tls_version           = "1.2"
  connection_policy             = "Proxy"
  public_network_access_enabled = false
  azuread_administrator {
    login_username              = var.sql_admin.login
    object_id                   = var.sql_admin.object_id
    tenant_id                   = data.azurerm_client_config.main.tenant_id
    azuread_authentication_only = true
  }
  tags = local.tags
}
resource "azurerm_mssql_database" "data" {
  name      = "application"
  server_id = azurerm_mssql_server.data.id
  sku_name  = "Basic"
  tags      = local.tags
}
resource "azurerm_storage_account" "data" {
  name                            = "st${var.name}private"
  location                        = var.location
  resource_group_name             = azurerm_resource_group.main.name
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  public_network_access           = "Disabled"
  tags                            = local.tags
}
resource "azurerm_key_vault" "data" {
  name                          = "kv-${var.name}-pv"
  location                      = var.location
  resource_group_name           = azurerm_resource_group.main.name
  tenant_id                     = data.azurerm_client_config.main.tenant_id
  sku_name                      = "standard"
  rbac_authorization_enabled    = true
  public_network_access_enabled = false
  purge_protection_enabled      = true
  tags                          = local.tags
}
locals {
  targets = {
    app   = { target = azurerm_linux_web_app.main.id, group = "sites", zone = "privatelink.azurewebsites.net", subnet = "ingress" }
    sql   = { target = azurerm_mssql_server.data.id, group = "sqlServer", zone = "privatelink.database.windows.net", subnet = "data" }
    blob  = { target = azurerm_storage_account.data.id, group = "blob", zone = "privatelink.blob.core.windows.net", subnet = "data" }
    vault = { target = azurerm_key_vault.data.id, group = "vault", zone = "privatelink.vaultcore.azure.net", subnet = "data" }
  }
  links    = merge([for key, target in local.targets : { for vnet, id in { app = azurerm_virtual_network.spoke["app"].id, endpoints = azurerm_virtual_network.spoke["endpoints"].id, hub = data.azurerm_virtual_network.hub.id } : "${key}-${vnet}" => { zone = key, vnet = vnet, id = id } if vnet != "hub" || var.existing_zone_group == null }]...)
  zone_ids = merge({ for key, z in azurerm_private_dns_zone.target : key => z.id }, { for key, z in data.azurerm_private_dns_zone.shared : key => z.id })
}
data "azurerm_private_dns_zone" "shared" {
  for_each            = var.existing_zone_group != null ? local.targets : {}
  name                = each.value.zone
  resource_group_name = var.existing_zone_group
}
resource "azurerm_private_dns_zone" "target" {
  for_each            = var.existing_zone_group == null ? local.targets : {}
  name                = each.value.zone
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "target" {
  for_each             = local.links
  name                 = "${var.name}-${each.value.vnet}"
  private_dns_zone_id  = local.zone_ids[each.value.zone]
  virtual_network_id   = each.value.id
  registration_enabled = false
  tags                 = local.tags
}
resource "azurerm_private_endpoint" "target" {
  for_each            = local.targets
  name                = "pe-${var.name}-${each.key}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.endpoints[each.value.subnet].id
  private_service_connection {
    name                           = each.key
    private_connection_resource_id = each.value.target
    is_manual_connection           = false
    subresource_names              = [each.value.group]
  }
  private_dns_zone_group {
    name                 = "private"
    private_dns_zone_ids = [local.zone_ids[each.key]]
  }
  tags = local.tags
}
resource "azurerm_firewall_policy_rule_collection_group" "data" {
  name               = "private-${var.name}"
  firewall_policy_id = var.hub.firewall_policy_id
  priority           = var.hub.rule_group_priority
  application_rule_collection {
    name     = "integration-to-private-data"
    priority = 100
    action   = "Allow"
    rule {
      name = "https-paas"
      protocols {
        type = "Https"
        port = 443
      }
      source_addresses  = [local.integration]
      destination_fqdns = ["${azurerm_storage_account.data.name}.blob.core.windows.net", "${azurerm_key_vault.data.name}.vault.azure.net"]
    }
    rule {
      name = "sql-proxy"
      protocols {
        type = "Mssql"
        port = 1433
      }
      source_addresses  = [local.integration]
      destination_fqdns = [azurerm_mssql_server.data.fully_qualified_domain_name]
    }
  }
}
resource "azurerm_role_assignment" "app" {
  for_each                         = { blob = { scope = azurerm_storage_account.data.id, role = "Storage Blob Data Reader" }, vault = { scope = azurerm_key_vault.data.id, role = "Key Vault Reader" } }
  principal_id                     = azurerm_linux_web_app.main.identity[0].principal_id
  scope                            = each.value.scope
  role_definition_name             = each.value.role
  skip_service_principal_aad_check = true
}
resource "azurerm_monitor_diagnostic_setting" "web" {
  name                       = "private-web"
  target_resource_id         = azurerm_linux_web_app.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category = "AppServiceHTTPLogs" }
}
output "web_host" { value = azurerm_linux_web_app.main.default_hostname }
output "scm_host" { value = "app-${var.name}.scm.azurewebsites.net" }
output "forwarding" { value = { zone = "azurewebsites.net", resolver = var.hub.resolver_ip } }
