# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = [var.vnet_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "cyclecloud" {
  name                 = "snet-cyclecloud"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.cyclecloud_subnet_cidr]
}

resource "azurerm_subnet" "hpc_nodes" {
  name                 = "snet-hpc-nodes"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.hpc_subnet_cidr]
}

resource "azurerm_storage_account" "main" {
  name                            = "st${var.project_name}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_storage_container" "cyclecloud_locker" {
  name                  = "cyclecloud-locker"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}



module "vm_cyclecloud" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "0.22.1"

  name                = "vm-cyclecloud-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
  account_credentials = {
    admin_credentials = {
      username                           = "azureadmin"
      generate_admin_password_or_ssh_key = false
      ssh_keys                           = [var.ssh_public_key]
    }
    password_authentication_disabled = true
  }
  sku_size = var.cyclecloud_vm_size
  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  source_image_reference = {
    publisher = "azurecyclecloud"
    offer     = "azure-cyclecloud"
    sku       = "cyclecloud8-gen2"
    version   = "latest"
  }
  plan = {
    name      = "cyclecloud8-gen2"
    product   = "azure-cyclecloud"
    publisher = "azurecyclecloud"
  }
  managed_identities = {
    system_assigned = true
  }
  network_interfaces = {
    primary = {
      name = "nic-cyclecloud-${local.resource_suffix}"
      tags = local.common_tags
      ip_configurations = {
        primary = {
          name                          = "internal"
          private_ip_address_allocation = "Dynamic"
          private_ip_subnet_resource_id = azurerm_subnet.cyclecloud.id
        }
      }
    }
  }
  zone                       = null
  os_type                    = "Linux"
  encryption_at_host_enabled = false
  enable_telemetry           = var.enable_avm_telemetry
}

resource "azurerm_role_assignment" "cyclecloud_contributor" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Contributor"
  principal_id         = module.vm_cyclecloud.system_assigned_mi_principal_id
}
