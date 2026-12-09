resource "azurerm_network_interface" "probe" {
  for_each            = local.probes
  name                = "nic-${local.prefix}-${each.key}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  ip_configuration {
    name                          = "ipv4"
    subnet_id                     = azurerm_subnet.workload[each.key].id
    primary                       = true
    private_ip_address_version    = "IPv4"
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.ipv4
  }
  ip_configuration {
    name                          = "ipv6"
    subnet_id                     = azurerm_subnet.workload[each.key].id
    primary                       = false
    private_ip_address_version    = "IPv6"
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.ipv6
  }

  depends_on = [azurerm_subnet_network_security_group_association.workload]
}

resource "azurerm_linux_virtual_machine" "probe" {
  for_each                        = local.probes
  name                            = "vm-${local.prefix}-${each.key}"
  location                        = azurerm_resource_group.main.location
  resource_group_name             = azurerm_resource_group.main.name
  size                            = "Standard_B2s"
  admin_username                  = var.probe_admin_username
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.probe[each.key].id]
  custom_data                     = base64encode(replace(replace(file("${path.module}/../probe.py"), "@@PEER4@@", local.probes[local.peer[each.key]].ipv4), "@@PEER6@@", local.probes[local.peer[each.key]].ipv6))
  tags                            = local.tags

  identity { type = "SystemAssigned" }
  admin_ssh_key {
    username   = var.probe_admin_username
    public_key = trimspace(var.probe_ssh_public_key)
  }
  source_image_reference {
    publisher = "Debian"
    offer     = "debian-13"
    sku       = "13-gen2"
    version   = "latest"
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  boot_diagnostics {}
  depends_on = [azurerm_virtual_network_peering.spoke_to_hub]
}
