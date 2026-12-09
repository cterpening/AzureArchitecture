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

resource "azurerm_subnet" "hpc" {
  name                 = "snet-hpc"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_storage_account" "main" {
  name                     = "sthpc${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Premium"
  account_replication_type = "LRS"
  account_kind             = "FileStorage"
  tags                     = local.tags
}

resource "azurerm_storage_share" "slurm" {
  name                 = "slurm-shared"
  storage_account_name = azurerm_storage_account.main.name
  quota                = 100
}



module "vm_cyclecloud" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "0.22.1"

  name                = "vm-cyclecloud-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  account_credentials = {
    admin_credentials = {
      username                           = "hpcadmin"
      generate_admin_password_or_ssh_key = false
      password                           = var.admin_password
    }
    password_authentication_disabled = false
  }
  sku_size = "Standard_D4s_v3"
  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  source_image_reference = {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
  managed_identities = {
    system_assigned = true
  }
  network_interfaces = {
    primary = {
      name = "nic-cyclecloud-${var.environment}"
      tags = local.tags
      ip_configurations = {
        primary = {
          name                          = "internal"
          private_ip_address_allocation = "Dynamic"
          private_ip_subnet_resource_id = azurerm_subnet.hpc.id
        }
      }
    }
  }
  zone                       = null
  os_type                    = "Linux"
  encryption_at_host_enabled = false
  enable_telemetry           = var.enable_avm_telemetry
}
