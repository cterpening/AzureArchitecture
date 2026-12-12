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

resource "azurerm_subnet" "confidential" {
  name                 = "snet-confidential"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}



module "vm_sgx" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "0.22.1"

  name                = "vm-sgx-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  account_credentials = {
    admin_credentials = {
      username                           = "azureadmin"
      generate_admin_password_or_ssh_key = false
      password                           = var.operator_access == null ? var.admin_password : null
      ssh_keys                           = var.operator_access == null ? [] : [var.operator_access.bootstrap_public_key]
    }
    password_authentication_disabled = var.operator_access != null
  }
  sku_size = "Standard_DC2s_v3"
  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  source_image_reference = {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }
  managed_identities = {
    system_assigned = true
  }
  network_interfaces = {
    primary = {
      name                    = "nic-sgx-${var.environment}"
      tags                    = local.tags
      network_security_groups = var.operator_access == null ? {} : { guest = { network_security_group_resource_id = azurerm_network_security_group.operator[0].id } }
      ip_configurations = {
        primary = {
          name                          = "internal"
          private_ip_address_allocation = "Dynamic"
          private_ip_subnet_resource_id = azurerm_subnet.confidential.id
        }
      }
    }
  }
  zone                       = null
  os_type                    = "Linux"
  encryption_at_host_enabled = false
  enable_telemetry           = var.enable_avm_telemetry
}
