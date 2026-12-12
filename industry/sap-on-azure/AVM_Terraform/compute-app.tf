# ---------------------------------------------------------------------------
# Application Server Availability Set
# ---------------------------------------------------------------------------

resource "azurerm_availability_set" "app" {
  name                         = local.avset_app_name
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  platform_fault_domain_count  = 2
  platform_update_domain_count = 5
  proximity_placement_group_id = azurerm_proximity_placement_group.main.id
  managed                      = true
  tags                         = local.common_tags
}

# ---------------------------------------------------------------------------
# Application Server NICs
# ---------------------------------------------------------------------------

resource "azurerm_network_interface" "app" {
  for_each = toset([for i in range(var.app_server_count) : tostring(i)])

  name                = "nic-app-${local.sap_sid_lower}-${each.key}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = local.application_ha ? "Static" : "Dynamic"
    private_ip_address            = local.application_ha ? try(var.sap_application.dispatcher_ips[tonumber(each.key)], null) : null
  }
}

# ---------------------------------------------------------------------------
# Application Server Virtual Machines
# ---------------------------------------------------------------------------

resource "azurerm_linux_virtual_machine" "app" {
  for_each = toset([for i in range(var.app_server_count) : tostring(i)])

  name                         = "vm-app-${local.sap_sid_lower}-${each.key}-${var.environment}"
  computer_name                = var.landscape_networking || local.application_ha ? "app-${local.sap_sid_lower}-${each.key}${var.site_code}" : null
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  size                         = var.app_vm_size
  admin_username               = var.admin_username
  availability_set_id          = azurerm_availability_set.app.id
  proximity_placement_group_id = azurerm_proximity_placement_group.main.id
  tags                         = local.common_tags

  network_interface_ids = [azurerm_network_interface.app[each.key].id]

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.admin_ssh_public_key
  }

  os_disk {
    name                 = "osdisk-app-${local.sap_sid_lower}-${each.key}-${var.environment}"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = var.app_os_disk_size_gb
  }

  source_image_reference {
    publisher = "SUSE"
    offer     = "sles-sap-15-sp5"
    sku       = "gen2"
    version   = "latest"
  }

  identity {
    type = "SystemAssigned"
  }
}
