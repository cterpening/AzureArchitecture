# ---------------------------------------------------------------------------
# Proximity Placement Group (shared by all SAP tiers)
# ---------------------------------------------------------------------------

resource "azurerm_proximity_placement_group" "main" {
  name                = local.ppg_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# ASCS Availability Set
# ---------------------------------------------------------------------------

resource "azurerm_availability_set" "ascs" {
  name                         = local.avset_ascs_name
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  platform_fault_domain_count  = 2
  platform_update_domain_count = 2
  proximity_placement_group_id = azurerm_proximity_placement_group.main.id
  managed                      = true
  tags                         = local.common_tags
}

# ---------------------------------------------------------------------------
# Internal Load Balancer — ASCS HA (conditional on enable_ha)
# ---------------------------------------------------------------------------

module "lb_ascs" {
  source  = "Azure/avm-res-network-loadbalancer/azurerm"
  version = "0.6.1"
  count   = var.enable_ha ? 1 : 0

  name             = local.ilb_ascs_name
  tags             = local.common_tags
  enable_telemetry = var.enable_avm_telemetry
  parent_id        = azurerm_resource_group.main.id
  location         = azurerm_resource_group.main.location
  sku              = "Standard"
  frontend_ip_configurations = merge({ main = { name = "ascs-frontend", frontend_private_ip_subnet_resource_id = azurerm_subnet.app.id, frontend_private_ip_address_allocation = "Dynamic", zones = null } },
    local.application_ha ? { for label, ip in { ers = var.sap_application.ers_vip, web = var.sap_application.web_vip } : label => {
      name                                          = "${label}-frontend", frontend_private_ip_subnet_resource_id = azurerm_subnet.app.id,
      frontend_private_ip_address_allocation        = "Static", frontend_private_ip_address = ip, zones = null
  } } : {})
}

resource "azurerm_lb_backend_address_pool" "ascs" {
  count = var.enable_ha ? 1 : 0

  name            = "ascs-backend"
  loadbalancer_id = module.lb_ascs[0].resource_id
}

resource "azurerm_lb_probe" "ascs" {
  count = var.enable_ha ? 1 : 0

  name            = "ascs-health-probe"
  loadbalancer_id = module.lb_ascs[0].resource_id
  protocol        = "Tcp"
  port            = local.ascs_probe_port
}

resource "azurerm_lb_rule" "ascs" {
  count = var.enable_ha ? 1 : 0

  name                           = "ascs-ha-rule"
  loadbalancer_id                = module.lb_ascs[0].resource_id
  protocol                       = "All"
  frontend_port                  = 0
  backend_port                   = 0
  frontend_ip_configuration_name = "ascs-frontend"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.ascs[0].id]
  probe_id                       = azurerm_lb_probe.ascs[0].id
  enable_floating_ip             = true
  idle_timeout_in_minutes        = 30
}

# ---------------------------------------------------------------------------
# ASCS / ERS NICs
# ---------------------------------------------------------------------------

resource "azurerm_network_interface" "ascs" {
  # 1 NIC when HA is off (ASCS only), 2 NICs when HA is on (ASCS + ERS)
  count = var.enable_ha ? 2 : 1

  name                = "nic-ascs-${local.sap_sid_lower}-${count.index}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_network_interface_backend_address_pool_association" "ascs" {
  count = var.enable_ha ? 2 : 0

  network_interface_id    = azurerm_network_interface.ascs[count.index].id
  ip_configuration_name   = "ipconfig"
  backend_address_pool_id = azurerm_lb_backend_address_pool.ascs[0].id
}

# ---------------------------------------------------------------------------
# ASCS / ERS Virtual Machines
# ---------------------------------------------------------------------------

resource "azurerm_linux_virtual_machine" "ascs" {
  count = var.enable_ha ? 2 : 1

  name                         = "vm-ascs-${local.sap_sid_lower}-${count.index}-${var.environment}"
  computer_name                = var.landscape_networking || local.application_ha ? "ascs-${local.sap_sid_lower}-${count.index}${var.site_code}" : null
  location                     = azurerm_resource_group.main.location
  resource_group_name          = azurerm_resource_group.main.name
  size                         = var.ascs_vm_size
  admin_username               = var.admin_username
  availability_set_id          = azurerm_availability_set.ascs.id
  proximity_placement_group_id = azurerm_proximity_placement_group.main.id
  tags                         = local.common_tags

  network_interface_ids = [azurerm_network_interface.ascs[count.index].id]

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.admin_ssh_public_key
  }

  os_disk {
    name                 = "osdisk-ascs-${local.sap_sid_lower}-${count.index}-${var.environment}"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = var.ascs_os_disk_size_gb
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
