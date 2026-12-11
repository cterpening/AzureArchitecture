terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azapi   = { source = "azure/azapi", version = "= 2.14.0" }
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

provider "azapi" {}
data "azurerm_client_config" "active" {}
variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,24}[a-z0-9]$", var.name))
    error_message = "Use a DNS label of 4–26 lowercase letters, digits and hyphens."
  }
}
variable "location" {
  type    = string
  default = "eastus2"
}
variable "ssh_public_key" { type = string }
variable "provider_app" {
  type        = object({ tenant_id = string, site_id = string, hostname = string, request_message = string })
  default     = null
  description = "Leave null in the provider deployment. In a separate consumer tenant, supply the provider's actual site information."
  validation {
    condition = var.provider_app == null ? true : (
      can(regex("(?i)^[0-9a-f-]{36}$", var.provider_app.tenant_id)) &&
      can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft[.]Web/sites/[^/]+$", var.provider_app.site_id)) &&
      can(regex("^[a-z0-9.-]+[.]azurewebsites[.]net$", var.provider_app.hostname)) &&
      length(trimspace(var.provider_app.request_message)) > 0 && length(var.provider_app.request_message) <= 140
    )
    error_message = "Provide the app tenant, full site ARM ID, actual Azure App Service hostname and a review message of 1–140 characters."
  }
}
variable "consumer_dns_record" {
  type        = string
  default     = ""
  description = "After approval, the provider confirms the relative A record name registered in its private zone. An empty value keeps consumer DNS unpublished."
  validation {
    condition     = var.consumer_dns_record == "" || (var.provider_app != null && can(regex("^[a-z0-9-]+([.][a-z0-9-]+)*$", var.consumer_dns_record)))
    error_message = "Only a consumer may publish a relative private app DNS name."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  group_name  = "rg-${var.name}"
  pe_name     = "pe-${var.name}"
  consumer    = var.provider_app != null
  publish     = var.consumer_dns_record != ""
  endpoint_ip = "10.64.1.10"
  site_id     = local.consumer ? var.provider_app.site_id : azurerm_linux_web_app.provider[0].id
  tags = merge({
    Environment        = "dev"
    Workload           = "cross-tenant-private-app"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
}
resource "azurerm_resource_group" "main" {
  name     = local.group_name
  location = var.location
  tags     = local.tags
}
resource "azurerm_service_plan" "provider" {
  count               = local.consumer ? 0 : 1
  name                = "asp-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku_name            = "P1v3"
  os_type             = "Linux"
  tags                = local.tags
}
resource "azurerm_linux_web_app" "provider" {
  count                         = local.consumer ? 0 : 1
  name                          = "app-${var.name}"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = var.location
  service_plan_id               = azurerm_service_plan.provider[0].id
  https_only                    = true
  public_network_access_enabled = false
  identity { type = "SystemAssigned" }
  site_config {
    always_on        = true
    app_command_line = "printf '%s' '${filebase64("${path.module}/../../../front-door-waf/regional-private-origins/origin.cjs")}' | base64 -d > /tmp/origin.cjs && exec node /tmp/origin.cjs"
    application_stack { node_version = "24-lts" }
  }
  app_settings = { ORIGIN_ROLE = "provider", DEPLOYMENT_REGION = var.location, ORIGIN_READY = "true" }
  tags         = local.tags
}
resource "azurerm_virtual_network" "local" {
  name                = "vnet-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  address_space       = ["10.64.0.0/16"]
  tags                = local.tags
}
resource "azurerm_subnet" "local" {
  for_each             = { endpoint = "10.64.1.0/24", client = "10.64.2.0/24" }
  name                 = each.key
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.local.name
  address_prefixes     = [each.value]
}
resource "azurerm_private_dns_zone" "apps" {
  name                = "privatelink.azurewebsites.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "local" {
  name                 = "local"
  private_dns_zone_id  = azurerm_private_dns_zone.apps.id
  virtual_network_id   = azurerm_virtual_network.local.id
  registration_enabled = false
  tags                 = local.tags
}
resource "azurerm_private_endpoint" "app" {
  name                = local.pe_name
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  subnet_id           = azurerm_subnet.local["endpoint"].id
  tags                = local.tags
  private_service_connection {
    name                           = "site"
    private_connection_resource_id = local.site_id
    subresource_names              = ["sites"]
    is_manual_connection           = local.consumer
    request_message                = local.consumer ? var.provider_app.request_message : null
  }
  ip_configuration {
    name               = "site"
    private_ip_address = local.endpoint_ip
    subresource_name   = "sites"
    member_name        = "sites"
  }
  dynamic "private_dns_zone_group" {
    for_each = local.consumer ? [] : [1]
    content {
      name                 = "provider-app"
      private_dns_zone_ids = [azurerm_private_dns_zone.apps.id]
    }
  }
  lifecycle {
    precondition {
      condition = !local.consumer ? true : (
        lower(var.provider_app.tenant_id) != lower(data.azurerm_client_config.active.tenant_id) &&
        lower(split("/", var.provider_app.site_id)[2]) != lower(data.azurerm_client_config.active.subscription_id)
      )
      error_message = "The consumer must authenticate in a different tenant and subscription from the provider."
    }
  }
}
data "azapi_resource" "approval" {
  count                  = local.publish ? 1 : 0
  type                   = "Microsoft.Network/privateEndpoints@2024-05-01"
  resource_id            = azurerm_private_endpoint.app.id
  response_export_values = ["properties.manualPrivateLinkServiceConnections"]
}
// DNS publication is a second deployment. Verify the existing request before changing
// anything and verify it again after any change planned for the endpoint itself.
data "azapi_resource" "before_changes" {
  count                  = local.publish ? 1 : 0
  type                   = "Microsoft.Network/privateEndpoints@2024-05-01"
  resource_id            = "/subscriptions/${data.azurerm_client_config.active.subscription_id}/resourceGroups/${local.group_name}/providers/Microsoft.Network/privateEndpoints/${local.pe_name}"
  response_export_values = ["properties.manualPrivateLinkServiceConnections"]
}
locals {
  observations = local.publish ? {
    before = data.azapi_resource.before_changes[0].output
    after  = data.azapi_resource.approval[0].output
  } : {}
  approved = { for stage, response in local.observations : stage => try(length([
    for conn in response.properties.manualPrivateLinkServiceConnections : conn
    if conn.properties.privateLinkServiceConnectionState.status == "Approved" &&
    lower(conn.properties.privateLinkServiceId) == lower(local.site_id) && toset(conn.properties.groupIds) == toset(["sites"])
  ]) == 1, false) }
}
resource "azurerm_private_dns_a_record" "consumer" {
  count               = local.publish ? 1 : 0
  name                = var.consumer_dns_record
  private_dns_zone_id = azurerm_private_dns_zone.apps.id
  ttl                 = 30
  records             = [local.endpoint_ip]
  tags                = local.tags
  lifecycle {
    precondition {
      condition     = local.approved.before
      error_message = "Consumer DNS requires an observed Approved manual sites connection to the exact provider web app."
    }
    precondition {
      condition     = local.approved.after
      error_message = "The exact sites connection must still be Approved after endpoint changes."
    }
  }
}
resource "azurerm_public_ip" "egress" {
  name                = "egress-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway" "client" {
  name                = "nat-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku_name            = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway_public_ip_association" "client" {
  nat_gateway_id       = azurerm_nat_gateway.client.id
  public_ip_address_id = azurerm_public_ip.egress.id
}
resource "azurerm_subnet_nat_gateway_association" "client" {
  subnet_id      = azurerm_subnet.local["client"].id
  nat_gateway_id = azurerm_nat_gateway.client.id
}
resource "azurerm_network_interface" "client" {
  name                = "nic-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
  ip_configuration {
    name                          = "local"
    subnet_id                     = azurerm_subnet.local["client"].id
    private_ip_address_allocation = "Dynamic"
  }
}
resource "azurerm_linux_virtual_machine" "client" {
  name                  = "client-${var.name}"
  resource_group_name   = azurerm_resource_group.main.name
  location              = var.location
  size                  = "Standard_B2s"
  network_interface_ids = [azurerm_network_interface.client.id]
  admin_username        = "azureuser"
  admin_ssh_key {
    username   = "azureuser"
    public_key = var.ssh_public_key
  }
  identity { type = "SystemAssigned" }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
  boot_diagnostics {}
  tags       = local.tags
  depends_on = [azurerm_nat_gateway_public_ip_association.client, azurerm_subnet_nat_gateway_association.client]
}
resource "azurerm_log_analytics_workspace" "local" {
  name                = "log-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "client" {
  name                       = "client-metrics"
  target_resource_id         = azurerm_network_interface.client.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.local.id
  enabled_metric { category = "AllMetrics" }
}
output "provider_app" {
  value = local.consumer ? null : { tenant_id = data.azurerm_client_config.active.tenant_id, site_id = local.site_id, hostname = azurerm_linux_web_app.provider[0].default_hostname }
}
output "private_endpoint_id" { value = azurerm_private_endpoint.app.id }
output "client_vm" { value = azurerm_linux_virtual_machine.client.name }
