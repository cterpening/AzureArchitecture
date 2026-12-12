terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
  }
}

variable "site" {
  type = object({
    sid                = string, tier = string, location = string, vnet_id = string, hub_id = string,
    app_cidr           = string, workspace_id = string, peer_id = optional(string),
    replication_source = optional(object({ id = string, location = string }))
  })
  validation {
    condition = (
      can(regex("^[A-Z][A-Z0-9]{2}$", var.site.sid)) &&
      contains(["sandbox", "development", "quality", "preproduction", "production", "recovery"], var.site.tier) &&
      alltrue([for id in [var.site.vnet_id, var.site.hub_id] : can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft.Network/virtualNetworks/[^/]+$", id))]) &&
      try(lower(split("/", var.site.vnet_id)[2]) != lower(split("/", var.site.hub_id)[2]), false) &&
      (var.site.peer_id == null || try(lower(split("/", var.site.peer_id)[2]) == lower(split("/", var.site.vnet_id)[2]) && lower(var.site.peer_id) != lower(var.site.vnet_id), false)) &&
      ((var.site.peer_id != null) == contains(["production", "recovery"], var.site.tier)) &&
      ((var.site.replication_source != null) == (var.site.tier == "recovery")) &&
      (var.site.replication_source == null || try(lower(var.site.replication_source.location) != lower(var.site.location), false))
    )
    error_message = "Use separate hub and workload subscriptions, pair only production and recovery and replicate only to recovery."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  hub  = split("/", var.site.hub_id)
  vnet = split("/", var.site.vnet_id)
  tags = merge({
    Environment = var.site.tier, Workload = "SAP-${var.site.sid}", ManagedBy = "Terraform",
    Owner       = "SAP Basis", CostCenter = "EnterpriseApps", DataClassification = "Confidential"
  }, var.tags)
  export = "sapmnt-${lower(var.site.sid)}"
}
provider "azurerm" {
  features {}
  subscription_id = local.vnet[2]
}
provider "azapi" {
  subscription_id = local.hub[2]
}

resource "azapi_resource" "hub" {
  type      = "Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01"
  parent_id = var.site.hub_id
  name      = "to-${local.vnet[8]}"
  body = {
    properties = {
      remoteVirtualNetwork      = { id = var.site.vnet_id }
      allowVirtualNetworkAccess = true
      allowForwardedTraffic     = true
      allowGatewayTransit       = true
      useRemoteGateways         = false
    }
  }
}
resource "azurerm_virtual_network_peering" "spoke" {
  name                      = "to-${local.hub[8]}"
  resource_group_name       = local.vnet[4]
  virtual_network_name      = local.vnet[8]
  remote_virtual_network_id = var.site.hub_id
  allow_forwarded_traffic   = true
  allow_gateway_transit     = false
  use_remote_gateways       = true
  depends_on                = [azapi_resource.hub]
}
resource "azurerm_virtual_network_peering" "recovery" {
  count                     = var.site.peer_id == null ? 0 : 1
  name                      = "to-sap-database-partner"
  resource_group_name       = local.vnet[4]
  virtual_network_name      = local.vnet[8]
  remote_virtual_network_id = var.site.peer_id
  allow_forwarded_traffic   = false
  allow_gateway_transit     = false
  use_remote_gateways       = false
  depends_on                = [azurerm_virtual_network_peering.spoke]
}
resource "azurerm_netapp_account" "site" {
  name                = "anf-${lower(var.site.sid)}-${var.site.tier}"
  location            = var.site.location
  resource_group_name = local.vnet[4]
  tags                = local.tags
  identity {
    type = "SystemAssigned"
  }
}
resource "azurerm_netapp_pool" "site" {
  name                = "premium"
  location            = var.site.location
  resource_group_name = local.vnet[4]
  account_name        = azurerm_netapp_account.site.name
  service_level       = "Premium"
  size_in_tb          = 4
  tags                = local.tags
}
resource "azurerm_netapp_volume" "sapmnt" {
  name                = local.export
  location            = var.site.location
  resource_group_name = local.vnet[4]
  account_name        = azurerm_netapp_account.site.name
  pool_name           = azurerm_netapp_pool.site.name
  subnet_id           = "${var.site.vnet_id}/subnets/snet-anf"
  volume_path         = local.export
  service_level       = "Premium"
  protocols           = ["NFSv4.1"]
  network_features    = "Standard"
  storage_quota_in_gb = 100
  tags                = local.tags
  export_policy_rule {
    rule_index          = 1
    allowed_clients     = [var.site.app_cidr]
    protocol            = ["NFSv4.1"]
    unix_read_only      = false
    unix_read_write     = true
    root_access_enabled = true
  }
  dynamic "data_protection_replication" {
    for_each = var.site.replication_source[*]
    content {
      endpoint_type             = "dst"
      remote_volume_location    = data_protection_replication.value.location
      remote_volume_resource_id = data_protection_replication.value.id
      replication_frequency     = "10minutes"
    }
  }
}

resource "azurerm_monitor_diagnostic_setting" "volume" {
  name                       = "sapmnt-metrics"
  target_resource_id         = azurerm_netapp_volume.sapmnt.id
  log_analytics_workspace_id = var.site.workspace_id
  enabled_metric {
    category = "AllMetrics"
  }
}
output "volume_id" { value = azurerm_netapp_volume.sapmnt.id }
