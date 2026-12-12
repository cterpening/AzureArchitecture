locals {
  policy_source    = replace(file("${path.module}/../inspection.nft"), "\r\n", "\n")
  bootstrap_source = replace(file("${path.module}/../appliance.cloud-config"), "\r\n", "\n")
}
resource "azurerm_public_ip" "nat" {
  for_each            = local.hubs
  name                = "pip-${var.name}-${each.key}"
  location            = each.value.region
  resource_group_name = azurerm_resource_group.network.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway" "security" {
  for_each            = local.hubs
  name                = "nat-${var.name}-${each.key}"
  location            = each.value.region
  resource_group_name = azurerm_resource_group.network.name
  sku_name            = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway_public_ip_association" "security" {
  for_each             = local.hubs
  nat_gateway_id       = azurerm_nat_gateway.security[each.key].id
  public_ip_address_id = azurerm_public_ip.nat[each.key].id
}
resource "azurerm_virtual_network" "security" {
  for_each            = local.hubs
  name                = "security-${var.name}-${each.key}"
  location            = each.value.region
  resource_group_name = azurerm_resource_group.network.name
  address_space       = [each.value.security]
  tags                = local.tags
}
resource "azurerm_subnet" "inspection" {
  for_each             = local.hubs
  name                 = "inspection"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.security[each.key].name
  address_prefixes     = [each.value.security]
}
resource "azurerm_subnet_nat_gateway_association" "inspection" {
  for_each       = local.hubs
  subnet_id      = azurerm_subnet.inspection[each.key].id
  nat_gateway_id = azurerm_nat_gateway.security[each.key].id
}
resource "azurerm_route_table" "egress" {
  for_each                      = local.hubs
  name                          = "rt-${var.name}-${each.key}"
  resource_group_name           = azurerm_resource_group.network.name
  location                      = each.value.region
  bgp_route_propagation_enabled = true
  route {
    name           = "internet"
    address_prefix = "0.0.0.0/0"
    next_hop_type  = "Internet"
  }
  tags = local.tags
}
resource "azurerm_subnet_route_table_association" "inspection" {
  for_each       = local.hubs
  subnet_id      = azurerm_subnet.inspection[each.key].id
  route_table_id = azurerm_route_table.egress[each.key].id
}
resource "azurerm_network_security_group" "inspection" {
  for_each            = local.hubs
  name                = "nsg-${var.name}-${each.key}"
  resource_group_name = azurerm_resource_group.network.name
  location            = each.value.region
  security_rule {
    name                       = "platform-health"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "AzureLoadBalancer"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "8080"
  }
  security_rule {
    name                       = "inspect-routed-https"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefixes    = [each.value.aggregate, "172.16.0.0/16"]
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "443"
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
resource "azurerm_lb" "inspection" {
  for_each            = local.hubs
  name                = "ilb-${var.name}-${each.key}"
  location            = each.value.region
  resource_group_name = azurerm_resource_group.network.name
  sku                 = "Standard"
  frontend_ip_configuration {
    name                          = "inspection"
    subnet_id                     = azurerm_subnet.inspection[each.key].id
    private_ip_address            = each.value.frontend
    private_ip_address_allocation = "Static"
    zones                         = ["1", "2", "3"]
  }
  tags = local.tags
}
resource "azurerm_lb_backend_address_pool" "nodes" {
  for_each        = local.hubs
  name            = "inspectors"
  loadbalancer_id = azurerm_lb.inspection[each.key].id
}
resource "azurerm_lb_probe" "ready" {
  for_each        = local.hubs
  name            = "policy-ready"
  loadbalancer_id = azurerm_lb.inspection[each.key].id
  protocol        = "Http"
  port            = 8080
  request_path    = "/ready"
}
resource "azurerm_lb_rule" "ha" {
  for_each                       = local.hubs
  name                           = "ha-ports"
  loadbalancer_id                = azurerm_lb.inspection[each.key].id
  frontend_ip_configuration_name = "inspection"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.nodes[each.key].id]
  probe_id                       = azurerm_lb_probe.ready[each.key].id
  protocol                       = "All"
  frontend_port                  = 0
  backend_port                   = 0
  disable_outbound_snat          = true
  floating_ip_enabled            = true
}
resource "azurerm_linux_virtual_machine_scale_set" "inspection" {
  for_each            = local.hubs
  name                = "nva-${var.name}-${each.key}"
  location            = each.value.region
  resource_group_name = azurerm_resource_group.network.name
  sku                 = "Standard_D4s_v5"
  instances           = 2
  zones               = ["1", "2"]
  zone_balance        = true
  admin_username      = "azureops"
  admin_ssh_key {
    username   = "azureops"
    public_key = var.ssh_public_key
  }
  disable_password_authentication = true
  custom_data                     = base64encode(replace(local.bootstrap_source, "__POLICY_BASE64__", base64encode(replace(local.policy_source, "__WORKLOAD__", each.value.aggregate))))
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  network_interface {
    name                           = "forwarding"
    primary                        = true
    ip_forwarding_enabled          = true
    accelerated_networking_enabled = true
    network_security_group_id      = azurerm_network_security_group.inspection[each.key].id
    ip_configuration {
      name                                   = "private"
      primary                                = true
      subnet_id                              = azurerm_subnet.inspection[each.key].id
      load_balancer_backend_address_pool_ids = [azurerm_lb_backend_address_pool.nodes[each.key].id]
    }
  }
  identity { type = "SystemAssigned" }
  boot_diagnostics {}
  tags       = local.tags
  depends_on = [azurerm_nat_gateway_public_ip_association.security, azurerm_subnet_nat_gateway_association.inspection, azurerm_subnet_route_table_association.inspection, azurerm_lb_rule.ha]
}
resource "azurerm_monitor_diagnostic_setting" "inspection" {
  for_each                   = local.hubs
  name                       = "inspection-lb-metrics"
  target_resource_id         = azurerm_lb.inspection[each.key].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.network.id
  enabled_metric { category = "AllMetrics" }
}
