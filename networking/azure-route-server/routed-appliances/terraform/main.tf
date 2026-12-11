terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
  }
}

provider "azurerm" {
  features {}
}
provider "azapi" {}

variable "region" {
  type = object({
    name           = string, region = string, routeServerId = string, subnetId = string, workspaceId = string, vaultId = string
    galleryImageId = string, sshPublicKey = string, vmSize = string, asn = number
    spokePrefixes  = list(string), remotePrefixes = list(string)
    nodes = map(object({
      zone = string, routerIp = string, standby = bool, underlayIpId = optional(string)
      tunnels = list(object({
        name     = string, listen_port = number, listen_from = string, address = string, peer_ip = string, peer_asn = number
        endpoint = string, peer_public_key = string, secret_uri = string, receive = list(string), send = list(string)
      }))
    }))
  })
  validation {
    condition = (
      length(var.region.nodes) == 2 && length([for n in values(var.region.nodes) : n if n.standby]) == 1 &&
      length(distinct([for n in values(var.region.nodes) : n.zone])) == 2 && length(distinct([for n in values(var.region.nodes) : n.routerIp])) == 2 &&
      var.region.asn != 65515 && (var.region.asn >= 64512 && var.region.asn <= 65534 || var.region.asn >= 4200000000 && var.region.asn <= 4294967294) &&
      length(var.region.spokePrefixes) > 0 && length(var.region.remotePrefixes) > 0 &&
      alltrue([for p in concat(var.region.spokePrefixes, var.region.remotePrefixes) : can(cidrnetmask(p)) && !endswith(p, "/0")]) &&
      alltrue([for n in values(var.region.nodes) : length(n.tunnels) > 0 && length(distinct([for t in n.tunnels : t.listen_port])) == length(n.tunnels)]) &&
      alltrue(flatten([for n in values(var.region.nodes) : [for t in n.tunnels :
        can(regex("^https://${lower(element(reverse(split("/", var.region.vaultId)), 0))}\\.vault\\.azure\\.net/secrets/[a-z0-9-]+$", lower(t.secret_uri))) &&
        t.listen_port > 0 && t.listen_port <= 65535 && can(cidrnetmask(t.listen_from)) && !endswith(t.listen_from, "/0")
      ]]))
    )
    error_message = "Use two zonally distinct edges with separate addresses, one standby and a private ASN. Limit the tunnel UDP sources and BGP prefixes and reference secrets in the nominated vault."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  tags = merge({ Environment = "dev", Workload = "routed-edge", Owner = "network-team", ManagedBy = "Terraform", CostCenter = "unassigned", DataClassification = "Internal" }, var.tags)
  # One identity can retrieve only the WireGuard secrets assigned to that node.
  bindings = merge([for name, node in var.region.nodes : { for secret in toset([for t in node.tunnels : element(reverse(split("/", t.secret_uri)), 0)]) :
    "${name}:${secret}" => { node = name, secret = secret }
  }]...)
}

resource "azurerm_resource_group" "edges" {
  name     = "rg-${var.region.name}"
  location = var.region.region
  tags     = local.tags
}

data "azapi_resource" "server" {
  type                   = "Microsoft.Network/virtualHubs@2023-11-01"
  resource_id            = var.region.routeServerId
  response_export_values = ["properties.virtualRouterIps"]
}

resource "azurerm_user_assigned_identity" "edge" {
  for_each            = var.region.nodes
  name                = "${var.region.name}-${each.key}"
  location            = azurerm_resource_group.edges.location
  resource_group_name = azurerm_resource_group.edges.name
  tags                = local.tags
}
resource "azurerm_role_assignment" "tunnel" {
  for_each             = local.bindings
  scope                = "${var.region.vaultId}/secrets/${each.value.secret}"
  role_definition_name = "Key Vault Secrets User"
  principal_type       = "ServicePrincipal"
  principal_id         = azurerm_user_assigned_identity.edge[each.value.node].principal_id
}

resource "azurerm_public_ip" "underlay" {
  for_each            = { for name, node in var.region.nodes : name => node if node.underlayIpId == null }
  name                = "${var.region.name}-${each.key}-udp"
  location            = azurerm_resource_group.edges.location
  resource_group_name = azurerm_resource_group.edges.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = [each.value.zone]
  tags                = local.tags
}

resource "azurerm_network_security_group" "edge" {
  for_each            = var.region.nodes
  name                = "${var.region.name}-${each.key}"
  location            = azurerm_resource_group.edges.location
  resource_group_name = azurerm_resource_group.edges.name
  tags                = local.tags
  security_rule {
    name                       = "azure-bgp"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefixes    = data.azapi_resource.server.output.properties.virtualRouterIps
    source_port_range          = "*"
    destination_address_prefix = each.value.routerIp
    destination_port_range     = "179"
  }
  dynamic "security_rule" {
    for_each = { for i, t in each.value.tunnels : t.name => { index = i, spec = t } }
    content {
      name                       = "overlay-${security_rule.key}"
      priority                   = 200 + security_rule.value.index
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Udp"
      source_address_prefix      = security_rule.value.spec.listen_from
      source_port_range          = "*"
      destination_address_prefix = each.value.routerIp
      destination_port_range     = tostring(security_rule.value.spec.listen_port)
    }
  }
  security_rule {
    name                         = "forward-spoke-traffic"
    priority                     = 500
    direction                    = "Inbound"
    access                       = "Allow"
    protocol                     = "*"
    source_address_prefixes      = var.region.spokePrefixes
    source_port_range            = "*"
    destination_address_prefixes = var.region.remotePrefixes
    destination_port_range       = "*"
  }
  security_rule {
    name                       = "deny-other-inbound"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "*"
  }
}
resource "azurerm_network_interface" "edge" {
  for_each              = var.region.nodes
  name                  = "${var.region.name}-${each.key}"
  location              = azurerm_resource_group.edges.location
  resource_group_name   = azurerm_resource_group.edges.name
  ip_forwarding_enabled = true
  tags                  = local.tags
  ip_configuration {
    name                          = "transit"
    primary                       = true
    subnet_id                     = var.region.subnetId
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.routerIp
    public_ip_address_id          = each.value.underlayIpId != null ? each.value.underlayIpId : azurerm_public_ip.underlay[each.key].id
  }
}
resource "azurerm_network_interface_security_group_association" "edge" {
  for_each                  = var.region.nodes
  network_interface_id      = azurerm_network_interface.edge[each.key].id
  network_security_group_id = azurerm_network_security_group.edge[each.key].id
}
resource "azurerm_linux_virtual_machine" "edge" {
  for_each            = var.region.nodes
  name                = "${var.region.name}-${each.key}"
  resource_group_name = azurerm_resource_group.edges.name
  location            = azurerm_resource_group.edges.location
  zone                = each.value.zone
  size                = var.region.vmSize
  source_image_id     = var.region.galleryImageId
  admin_username      = "edgeadmin"
  admin_ssh_key {
    username   = "edgeadmin"
    public_key = var.region.sshPublicKey
  }
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.edge[each.key].id]
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.edge[each.key].id]
  }
  boot_diagnostics {}
  custom_data = base64encode(replace(file("${path.module}/../guest/cloud-init.yaml"), "__PROFILE__", base64encode(jsonencode({
    router_id = each.value.routerIp, azure_peers = data.azapi_resource.server.output.properties.virtualRouterIps,
    client_id = azurerm_user_assigned_identity.edge[each.key].client_id,
    edge      = { asn = var.region.asn, standby = each.value.standby, spoke_prefixes = var.region.spokePrefixes, remote_prefixes = var.region.remotePrefixes, tunnels = each.value.tunnels }
  }))))
  tags       = local.tags
  depends_on = [azurerm_network_interface_security_group_association.edge, azurerm_role_assignment.tunnel]
}
resource "azurerm_route_server_bgp_connection" "edge" {
  for_each        = var.region.nodes
  name            = "${var.region.name}-${each.key}"
  route_server_id = var.region.routeServerId
  peer_asn        = var.region.asn
  peer_ip         = each.value.routerIp
  depends_on      = [azurerm_linux_virtual_machine.edge]
}
resource "azurerm_monitor_diagnostic_setting" "edge" {
  for_each                   = var.region.nodes
  name                       = "edge-metrics"
  target_resource_id         = azurerm_linux_virtual_machine.edge[each.key].id
  log_analytics_workspace_id = var.region.workspaceId
  enabled_metric { category = "AllMetrics" }
}
output "underlay_ip_ids" {
  value = { for name, node in var.region.nodes : name => node.underlayIpId != null ? node.underlayIpId : azurerm_public_ip.underlay[name].id }
}
