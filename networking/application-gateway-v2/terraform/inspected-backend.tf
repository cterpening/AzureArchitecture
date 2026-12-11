locals {
  inspected_backend = var.inspected_backend_ssh_public_key != null
  gateway_prefix    = "10.0.1.0/24"
  backend_prefix    = "10.0.3.0/24"
  backend_ip        = cidrhost(local.backend_prefix, 4)
}

resource "azurerm_subnet" "firewall" {
  count                = local.inspected_backend ? 1 : 0
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/26"]
}

resource "azurerm_subnet" "backend" {
  count                = local.inspected_backend ? 1 : 0
  name                 = "snet-backend"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [local.backend_prefix]
}

resource "azurerm_network_security_group" "backend" {
  count               = local.inspected_backend ? 1 : 0
  name                = "nsg-appgw-backend-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  security_rule {
    name                       = "AllowGatewayHTTP"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = local.gateway_prefix
    source_port_range          = "*"
    destination_address_prefix = local.backend_ip
    destination_port_range     = "80"
  }
  security_rule {
    name                       = "DenyOtherInbound"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "backend" {
  count                     = local.inspected_backend ? 1 : 0
  subnet_id                 = azurerm_subnet.backend[0].id
  network_security_group_id = azurerm_network_security_group.backend[0].id
}

resource "azurerm_public_ip" "firewall" {
  count               = local.inspected_backend ? 1 : 0
  name                = "pip-firewall-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_firewall" "inspection" {
  count               = local.inspected_backend ? 1 : 0
  name                = "afw-appgw-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  tags                = local.tags

  ip_configuration {
    name                 = "firewall-ip"
    subnet_id            = azurerm_subnet.firewall[0].id
    public_ip_address_id = azurerm_public_ip.firewall[0].id
  }
}

resource "azurerm_firewall_network_rule_collection" "gateway_http" {
  count               = local.inspected_backend ? 1 : 0
  name                = "gateway-to-backend"
  azure_firewall_name = azurerm_firewall.inspection[0].name
  resource_group_name = azurerm_resource_group.main.name
  priority            = 100
  action              = "Allow"

  rule {
    name                  = "gateway-http"
    source_addresses      = [local.gateway_prefix]
    destination_addresses = [local.backend_ip]
    destination_ports     = ["80"]
    protocols             = ["TCP"]
  }
}

resource "azurerm_route_table" "inspected" {
  for_each            = local.inspected_backend ? toset(["gateway", "backend"]) : toset([])
  name                = "rt-appgw-${each.key}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  dynamic "route" {
    for_each = each.key == "gateway" ? { to-backend = local.backend_prefix } : { to-gateway = local.gateway_prefix, outbound = "0.0.0.0/0" }
    content {
      name                   = route.key
      address_prefix         = route.value
      next_hop_type          = "VirtualAppliance"
      next_hop_in_ip_address = azurerm_firewall.inspection[0].ip_configuration[0].private_ip_address
    }
  }
}

resource "azurerm_subnet_route_table_association" "inspected" {
  for_each       = azurerm_route_table.inspected
  subnet_id      = each.key == "gateway" ? azurerm_subnet.appgw.id : azurerm_subnet.backend[0].id
  route_table_id = each.value.id
}

resource "azurerm_network_interface" "backend" {
  count               = local.inspected_backend ? 1 : 0
  name                = "nic-appgw-backend-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.backend[0].id
    private_ip_address_allocation = "Static"
    private_ip_address            = local.backend_ip
  }
}

resource "azurerm_linux_virtual_machine" "backend" {
  count                           = local.inspected_backend ? 1 : 0
  name                            = "vm-appgw-backend-${var.environment}"
  location                        = azurerm_resource_group.main.location
  resource_group_name             = azurerm_resource_group.main.name
  size                            = "Standard_B2s"
  admin_username                  = "azureuser"
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.backend[0].id]
  custom_data                     = filebase64("${path.module}/../backend-cloud-init.yaml")
  tags                            = local.tags

  admin_ssh_key {
    username   = "azureuser"
    public_key = var.inspected_backend_ssh_public_key
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
