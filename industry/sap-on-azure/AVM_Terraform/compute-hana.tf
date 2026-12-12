# ---------------------------------------------------------------------------
# HANA Availability Set
# ---------------------------------------------------------------------------

resource "azurerm_availability_set" "hana" {
  name                         = local.avset_hana_name
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  platform_fault_domain_count  = 2
  platform_update_domain_count = 2
  proximity_placement_group_id = azurerm_proximity_placement_group.main.id
  managed                      = true
  tags                         = local.common_tags
}

# ---------------------------------------------------------------------------
# Internal Load Balancer — HANA HA (conditional on enable_ha)
# ---------------------------------------------------------------------------

module "lb_hana" {
  source  = "Azure/avm-res-network-loadbalancer/azurerm"
  version = "0.6.1"
  count   = var.enable_ha ? 1 : 0

  name                       = local.ilb_hana_name
  tags                       = local.common_tags
  enable_telemetry           = var.enable_avm_telemetry
  parent_id                  = azurerm_resource_group.main.id
  location                   = azurerm_resource_group.main.location
  sku                        = "Standard"
  frontend_ip_configurations = { main = { name = "hana-frontend", frontend_private_ip_subnet_resource_id = azurerm_subnet.db.id, frontend_private_ip_address_allocation = "Dynamic", zones = null } }
}

resource "azurerm_lb_backend_address_pool" "hana" {
  count = var.enable_ha ? 1 : 0

  name            = "hana-backend"
  loadbalancer_id = module.lb_hana[0].resource_id
}

resource "azurerm_lb_probe" "hana" {
  count = var.enable_ha ? 1 : 0

  name            = "hana-health-probe"
  loadbalancer_id = module.lb_hana[0].resource_id
  protocol        = "Tcp"
  port            = local.hana_probe_port
}

resource "azurerm_lb_rule" "hana" {
  count = var.enable_ha ? 1 : 0

  name                           = "hana-ha-rule"
  loadbalancer_id                = module.lb_hana[0].resource_id
  protocol                       = "All"
  frontend_port                  = 0
  backend_port                   = 0
  frontend_ip_configuration_name = "hana-frontend"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.hana[0].id]
  probe_id                       = azurerm_lb_probe.hana[0].id
  enable_floating_ip             = true
  idle_timeout_in_minutes        = 30
}

# ---------------------------------------------------------------------------
# HANA NICs
# ---------------------------------------------------------------------------

resource "azurerm_network_interface" "hana" {
  count = var.enable_ha ? 2 : 1

  name                = "nic-hana-${local.sap_sid_lower}-${count.index}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.db.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_network_interface_backend_address_pool_association" "hana" {
  count = var.enable_ha ? 2 : 0

  network_interface_id    = azurerm_network_interface.hana[count.index].id
  ip_configuration_name   = "ipconfig"
  backend_address_pool_id = azurerm_lb_backend_address_pool.hana[0].id
}

# ---------------------------------------------------------------------------
# HANA Virtual Machines
# ---------------------------------------------------------------------------

resource "azurerm_linux_virtual_machine" "hana" {
  count = var.enable_ha ? 2 : 1

  name                         = "vm-hana-${local.sap_sid_lower}-${count.index}-${var.environment}"
  computer_name                = var.landscape_networking || local.hana_protected ? "hana-${local.sap_sid_lower}-${count.index}${var.site_code}" : null
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  size                         = var.hana_vm_size
  admin_username               = var.admin_username
  availability_set_id          = azurerm_availability_set.hana.id
  proximity_placement_group_id = azurerm_proximity_placement_group.main.id
  tags                         = local.common_tags

  network_interface_ids = [azurerm_network_interface.hana[count.index].id]

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.admin_ssh_public_key
  }

  os_disk {
    name                 = "osdisk-hana-${local.sap_sid_lower}-${count.index}-${var.environment}"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = var.hana_os_disk_size_gb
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

# ---------------------------------------------------------------------------
# HANA Data Disks
# ---------------------------------------------------------------------------

resource "azurerm_managed_disk" "hana_data" {
  count = var.enable_ha ? 2 : 1

  name                 = "disk-hana-data-${local.sap_sid_lower}-${count.index}-${var.environment}"
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.hana_data_disk_size_gb
  tags                 = local.common_tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "hana_data" {
  count = var.enable_ha ? 2 : 1

  managed_disk_id    = azurerm_managed_disk.hana_data[count.index].id
  virtual_machine_id = azurerm_linux_virtual_machine.hana[count.index].id
  lun                = 0
  caching            = "None"
}

resource "azurerm_managed_disk" "hana_log" {
  count = var.enable_ha ? 2 : 1

  name                 = "disk-hana-log-${local.sap_sid_lower}-${count.index}-${var.environment}"
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.hana_log_disk_size_gb
  tags                 = local.common_tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "hana_log" {
  count = var.enable_ha ? 2 : 1

  managed_disk_id    = azurerm_managed_disk.hana_log[count.index].id
  virtual_machine_id = azurerm_linux_virtual_machine.hana[count.index].id
  lun                = 1
  caching            = "None"
}

resource "azurerm_managed_disk" "hana_shared" {
  count = var.enable_ha ? 2 : 1

  name                 = "disk-hana-shared-${local.sap_sid_lower}-${count.index}-${var.environment}"
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.hana_shared_disk_size_gb
  tags                 = local.common_tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "hana_shared" {
  count = var.enable_ha ? 2 : 1

  managed_disk_id    = azurerm_managed_disk.hana_shared[count.index].id
  virtual_machine_id = azurerm_linux_virtual_machine.hana[count.index].id
  lun                = 2
  caching            = "ReadOnly"
}

resource "azurerm_managed_disk" "hana_backup" {
  count = var.enable_ha ? 2 : 1

  name                 = "disk-hana-backup-${local.sap_sid_lower}-${count.index}-${var.environment}"
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  storage_account_type = "Standard_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.hana_backup_disk_size_gb
  tags                 = local.common_tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "hana_backup" {
  count = var.enable_ha ? 2 : 1

  managed_disk_id    = azurerm_managed_disk.hana_backup[count.index].id
  virtual_machine_id = azurerm_linux_virtual_machine.hana[count.index].id
  lun                = 3
  caching            = "None"
}
