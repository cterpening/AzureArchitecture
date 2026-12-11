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
  type    = string
  default = "deptwan"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,15}$", var.name))
    error_message = "Use a lowercase prefix of 3–16 characters."
  }
}
variable "location" {
  type    = string
  default = "eastus2"
}
variable "ssh_public_key" { type = string }
variable "branch_peering_id" {
  type        = string
  default     = ""
  description = "Optional provider-provisioned, same-subscription ExpressRoute AzurePrivatePeering ID."
  validation {
    condition     = var.branch_peering_id == "" || can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft.Network/expressRouteCircuits/[^/]+/peerings/AzurePrivatePeering$", var.branch_peering_id))
    error_message = "Provide a full ExpressRoute private peering resource ID."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  topology    = jsondecode(file("${path.module}/../topology.json"))
  networks    = local.topology.networks
  appliances  = { for k, n in local.networks : k => n if can(n.appliance) }
  spokes      = { for k, n in local.networks : k => n if !can(n.appliance) }
  connections = { for k, n in local.networks : k => n if k == "otTransit" || n.department == "it" }
  pairs = merge([for k, n in local.spokes : {
    "${k}-to-inspection" = { from = k, to = "${n.department}Transit" }
    "inspection-to-${k}" = { from = "${n.department}Transit", to = k }
  }]...)
  tags = merge({
    Environment        = "dev"
    Workload           = "department-routing"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
}
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = local.tags
}
resource "azurerm_virtual_wan" "main" {
  name                = "wan-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  type                = "Standard"
  tags                = local.tags
}
resource "azurerm_virtual_hub" "main" {
  name                = "hub-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  virtual_wan_id      = azurerm_virtual_wan.main.id
  address_prefix      = local.topology.hub
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_virtual_network" "nets" {
  for_each            = local.networks
  name                = "vnet-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  address_space       = [each.value.prefix]
  tags                = local.tags
}
resource "azurerm_subnet" "nets" {
  for_each             = local.networks
  name                 = "workload"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.nets[each.key].name
  address_prefixes     = [each.value.subnet]
}
resource "azurerm_virtual_network_peering" "transit" {
  for_each                     = local.pairs
  name                         = each.key
  resource_group_name          = azurerm_resource_group.main.name
  virtual_network_name         = azurerm_virtual_network.nets[each.value.from].name
  remote_virtual_network_id    = azurerm_virtual_network.nets[each.value.to].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
}
resource "azurerm_route_table" "workloads" {
  for_each                      = local.spokes
  name                          = "udr-${each.key}"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = var.location
  bgp_route_propagation_enabled = each.value.department == "it"
  tags                          = local.tags
  route {
    name                   = "default-via-inspection"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = local.appliances["${each.value.department}Transit"].appliance
  }
  dynamic "route" {
    for_each = each.value.department == "it" ? [local.topology.performanceAggregate] : ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
    content {
      name                   = "inspect-${replace(replace(route.value, ".", "-"), "/", "-")}"
      address_prefix         = route.value
      next_hop_type          = "VirtualAppliance"
      next_hop_in_ip_address = local.appliances["${each.value.department}Transit"].appliance
    }
  }
}
resource "azurerm_subnet_route_table_association" "workloads" {
  for_each       = local.spokes
  subnet_id      = azurerm_subnet.nets[each.key].id
  route_table_id = azurerm_route_table.workloads[each.key].id
}
resource "azurerm_virtual_hub_route_table" "performance" {
  name           = "performance"
  virtual_hub_id = azurerm_virtual_hub.main.id
  labels         = ["department-performance"]
}
resource "azurerm_virtual_hub_connection" "nets" {
  for_each                  = local.connections
  name                      = "connection-${each.key}"
  virtual_hub_id            = azurerm_virtual_hub.main.id
  remote_virtual_network_id = azurerm_virtual_network.nets[each.key].id
  internet_security_enabled = false
  routing {
    associated_route_table_id = each.key == "otTransit" ? azurerm_virtual_hub.main.default_route_table_id : azurerm_virtual_hub_route_table.performance.id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.main.default_route_table_id]
      labels          = []
    }
    dynamic "static_vnet_route" {
      for_each = each.key == "otTransit" ? [local.topology.secureAggregate] : []
      content {
        name                = "inspect-ot"
        address_prefixes    = [static_vnet_route.value]
        next_hop_ip_address = local.appliances["otTransit"].appliance
      }
    }
  }
}
resource "azurerm_virtual_hub_route_table_route" "to_ot" {
  for_each          = { default = azurerm_virtual_hub.main.default_route_table_id, performance = azurerm_virtual_hub_route_table.performance.id }
  route_table_id    = each.value
  name              = "ot-via-inspection"
  destinations_type = "CIDR"
  destinations      = [local.topology.secureAggregate]
  next_hop_type     = "ResourceId"
  next_hop          = azurerm_virtual_hub_connection.nets["otTransit"].id
}
resource "azurerm_express_route_gateway" "branch" {
  count               = var.branch_peering_id == "" ? 0 : 1
  name                = "er-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  virtual_hub_id      = azurerm_virtual_hub.main.id
  scale_units         = 1
  tags                = local.tags
}
resource "azurerm_express_route_connection" "branch" {
  count                            = var.branch_peering_id == "" ? 0 : 1
  name                             = "department-branch"
  express_route_gateway_id         = azurerm_express_route_gateway.branch[0].id
  express_route_circuit_peering_id = var.branch_peering_id
  routing {
    associated_route_table_id = azurerm_virtual_hub.main.default_route_table_id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.main.default_route_table_id, azurerm_virtual_hub_route_table.performance.id]
      labels          = []
    }
  }
}
resource "azurerm_public_ip" "outbound" {
  for_each            = local.appliances
  name                = "pip-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway" "outbound" {
  for_each            = local.appliances
  name                = "nat-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku_name            = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway_public_ip_association" "outbound" {
  for_each             = local.appliances
  nat_gateway_id       = azurerm_nat_gateway.outbound[each.key].id
  public_ip_address_id = azurerm_public_ip.outbound[each.key].id
}
resource "azurerm_subnet_nat_gateway_association" "outbound" {
  for_each       = local.appliances
  subnet_id      = azurerm_subnet.nets[each.key].id
  nat_gateway_id = azurerm_nat_gateway.outbound[each.key].id
}
resource "azurerm_network_interface" "appliance" {
  for_each              = local.appliances
  name                  = "nic-${var.name}-${each.key}"
  resource_group_name   = azurerm_resource_group.main.name
  location              = var.location
  ip_forwarding_enabled = true
  tags                  = local.tags
  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.nets[each.key].id
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.appliance
  }
}
resource "azurerm_linux_virtual_machine" "appliance" {
  for_each            = local.appliances
  name                = "nva-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  size                = "Standard_D2s_v5"
  admin_username      = "azureuser"
  admin_ssh_key {
    username   = "azureuser"
    public_key = var.ssh_public_key
  }
  network_interface_ids = [azurerm_network_interface.appliance[each.key].id]
  custom_data           = filebase64("${path.module}/../appliance.cloud-config")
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
  depends_on = [azurerm_subnet_nat_gateway_association.outbound, azurerm_nat_gateway_public_ip_association.outbound]
}
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "nic" {
  for_each                   = local.appliances
  name                       = "nva-forwarding"
  target_resource_id         = azurerm_network_interface.appliance[each.key].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_metric { category = "AllMetrics" }
}
output "workload_subnet_ids" { value = { for k, s in local.spokes : k => azurerm_subnet.nets[k].id } }
output "inspection_addresses" { value = { for k, n in local.appliances : k => n.appliance } }
