# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_subnet" "lb" {
  name                 = "snet-lb"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/24"]
}

resource "azurerm_public_ip" "lb" {
  name                = "pip-lb-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.tags
}

module "lb_main" {
  source  = "Azure/avm-res-network-loadbalancer/azurerm"
  version = "0.6.1"

  name                       = "lb-${var.workload}-${var.environment}"
  tags                       = local.tags
  enable_telemetry           = var.enable_avm_telemetry
  parent_id                  = azurerm_resource_group.main.id
  location                   = azurerm_resource_group.main.location
  sku                        = "Standard"
  frontend_ip_configurations = { main = { name = "fe-config", public_ip_address_resource_id = azurerm_public_ip.lb.id, zones = ["1", "2", "3"] } }
}

resource "azurerm_linux_virtual_machine_scale_set" "main" {
  name                            = "vmss-${var.workload}-${var.environment}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  sku                             = "Standard_D2s_v3"
  instances                       = 3
  admin_username                  = "azureadmin"
  disable_password_authentication = false
  admin_password                  = var.admin_password
  zones                           = ["1", "2", "3"]
  zone_balance                    = true
  tags                            = local.tags

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  network_interface {
    name    = "nic-vmss"
    primary = true

    ip_configuration {
      name      = "ipconfig"
      primary   = true
      subnet_id = azurerm_subnet.app.id
    }
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_redis_cache" "main" {
  name                = "redis-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  capacity            = 1
  family              = "P"
  sku_name            = "Premium"
  redis_version       = "6"
  zones               = ["1", "2"]
  tags                = local.tags
}
