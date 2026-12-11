terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_client_config" "active" {}
variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{5,15}$", var.name))
    error_message = "Use 6–16 lowercase letters and digits, starting with a letter. The resulting ASE and Cosmos names must be globally unique."
  }
}
variable "location" {
  type    = string
  default = "eastus2"
}
variable "listener_host" { type = string }
variable "certificate_identity_id" {
  type        = string
  description = "Existing identity permitted to read the listener certificate secret."
}
variable "certificate_secret_uri" {
  type = string
  validation {
    condition     = can(regex("^https://[a-z0-9-]+[.]vault[.]azure[.]net/secrets/[a-zA-Z0-9-]+/?$", var.certificate_secret_uri))
    error_message = "Supply a versionless Key Vault HTTPS secret URI."
  }
}
variable "app_registrations" {
  type = object({ web = string, api = string })
  validation {
    condition     = var.app_registrations.web != var.app_registrations.api && alltrue([for id in values(var.app_registrations) : can(regex("(?i)^[a-f0-9]{8}-([a-f0-9]{4}-){3}[a-f0-9]{12}$", id))])
    error_message = "Supply two distinct Microsoft Entra application client IDs."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
variable "high_availability_enabled" {
  type        = bool
  default     = false
  description = "Enable the single-region zonal deployment and private Azure Managed Redis cache."
}
locals {
  tags = merge({
    Environment        = "dev"
    Workload           = "enterprise-ase"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
  start_command = "printf '%s' \"$APP_SOURCE_B64\" | base64 -d > /tmp/enterprise.cjs && exec node /tmp/enterprise.cjs"
  cache_setup   = "printf '%s' \"$CACHE_SOURCE_B64\" | base64 -d > /tmp/cache.cjs && "
  zones         = var.high_availability_enabled ? ["1", "2", "3"] : null
  networks      = { gateway = "10.68.0.0/24", AzureFirewallSubnet = "10.68.1.0/26", endpoints = "10.68.2.0/24" }
}
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = local.tags
}
resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.68.0.0/16"]
  tags                = local.tags
}
resource "azurerm_subnet" "main" {
  for_each             = local.networks
  name                 = each.key
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [each.value]
}
resource "azurerm_subnet" "ase" {
  name                 = "apps"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.68.3.0/24"]
  delegation {
    name = "ase"
    service_delegation {
      name    = "Microsoft.Web/hostingEnvironments"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}
resource "azurerm_public_ip" "main" {
  zones               = local.zones
  for_each            = toset(["gateway", "firewall"])
  name                = "pip-${each.key}-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_firewall" "egress" {
  zones               = local.zones
  name                = "fw-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  ip_configuration {
    name                 = "egress"
    subnet_id            = azurerm_subnet.main["AzureFirewallSubnet"].id
    public_ip_address_id = azurerm_public_ip.main["firewall"].id
  }
  tags = local.tags
}
resource "azurerm_firewall_network_rule_collection" "entra" {
  name                = "managed-authentication"
  resource_group_name = azurerm_resource_group.main.name
  azure_firewall_name = azurerm_firewall.egress.name
  priority            = 200
  action              = "Allow"
  rule {
    name                  = "entra-https"
    source_addresses      = azurerm_subnet.ase.address_prefixes
    destination_addresses = ["AzureActiveDirectory"]
    destination_ports     = ["443"]
    protocols             = ["TCP"]
  }
}
resource "azurerm_route_table" "ase" {
  name                = "rt-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  route {
    name                   = "inspected-egress"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = one(azurerm_firewall.egress.ip_configuration).private_ip_address
  }
  tags = local.tags
}
resource "azurerm_subnet_route_table_association" "ase" {
  subnet_id      = azurerm_subnet.ase.id
  route_table_id = azurerm_route_table.ase.id
}
resource "azurerm_app_service_environment_v3" "main" {
  zone_redundant               = var.high_availability_enabled
  name                         = "ase-${var.name}"
  resource_group_name          = azurerm_resource_group.main.name
  subnet_id                    = azurerm_subnet.ase.id
  internal_load_balancing_mode = "Web, Publishing"
  tags                         = local.tags
  depends_on                   = [azurerm_subnet_route_table_association.ase, azurerm_firewall_network_rule_collection.entra]
}
resource "azurerm_private_dns_zone" "ase" {
  name                = "${azurerm_app_service_environment_v3.main.name}.appserviceenvironment.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_private_dns_a_record" "ase" {
  for_each            = toset(["*", "@", "*.scm"])
  name                = each.key
  private_dns_zone_id = azurerm_private_dns_zone.ase.id
  ttl                 = 60
  records             = azurerm_app_service_environment_v3.main.internal_inbound_ip_addresses
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "ase" {
  name                = "workload"
  private_dns_zone_id = azurerm_private_dns_zone.ase.id
  virtual_network_id  = azurerm_virtual_network.main.id
  tags                = local.tags
}
resource "azurerm_service_plan" "main" {
  name                       = "plan-${var.name}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = var.location
  os_type                    = "Linux"
  sku_name                   = "I1v2"
  worker_count               = var.high_availability_enabled ? 3 : 2
  zone_balancing_enabled     = var.high_availability_enabled
  app_service_environment_id = azurerm_app_service_environment_v3.main.id
  tags                       = local.tags
}
resource "azurerm_user_assigned_identity" "app" {
  for_each            = toset(["web", "api"])
  name                = "id-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}
resource "azurerm_linux_web_app" "app" {
  for_each                                       = toset(["web", "api"])
  name                                           = "${each.key}-${var.name}"
  resource_group_name                            = azurerm_resource_group.main.name
  location                                       = var.location
  service_plan_id                                = azurerm_service_plan.main.id
  https_only                                     = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app[each.key].id]
  }
  site_config {
    always_on           = true
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
    app_command_line    = each.key == "web" && var.high_availability_enabled ? "${local.cache_setup}${local.start_command}" : local.start_command
    application_stack { node_version = "24-lts" }
    ip_restriction_default_action = "Deny"
    scm_use_main_ip_restriction   = true
    ip_restriction {
      name       = "upstream"
      priority   = 100
      action     = "Allow"
      ip_address = each.key == "web" ? local.networks.gateway : one(azurerm_subnet.ase.address_prefixes)
    }
  }
  app_settings = merge({
    APP_ROLE           = each.key
    APP_SOURCE_B64     = filebase64("${path.module}/../app.cjs")
    IDENTITY_CLIENT_ID = azurerm_user_assigned_identity.app[each.key].client_id
    }, each.key == "web" ? {
    API_RESOURCE          = "api://${var.app_registrations.api}"
    API_URL               = "https://api-${var.name}.${azurerm_private_dns_zone.ase.name}"
    } : { COSMOS_URL      = azurerm_cosmosdb_account.data.endpoint }, each.key == "web" && var.high_availability_enabled ? {
    CACHE_SOURCE_B64      = filebase64("${path.module}/../cache.cjs")
    REDIS_HOST            = azurerm_managed_redis.catalog[0].hostname
    IDENTITY_PRINCIPAL_ID = azurerm_user_assigned_identity.app["web"].principal_id
  } : {})
  auth_settings_v2 {
    auth_enabled           = true
    require_authentication = true
    require_https          = true
    unauthenticated_action = "Return401"
    excluded_paths         = each.key == "web" ? ["/health"] : []
    active_directory_v2 {
      client_id            = var.app_registrations[each.key]
      tenant_auth_endpoint = "https://login.microsoftonline.com/${data.azurerm_client_config.active.tenant_id}/v2.0"
      allowed_audiences    = ["api://${var.app_registrations[each.key]}", var.app_registrations[each.key]]
      allowed_applications = each.key == "api" ? [azurerm_user_assigned_identity.app["web"].client_id] : []
    }
    login { token_store_enabled = false }
  }
  tags = local.tags
}
output "public_ip" { value = azurerm_public_ip.main["gateway"].ip_address }
output "data_endpoint" { value = azurerm_cosmosdb_account.data.endpoint }
