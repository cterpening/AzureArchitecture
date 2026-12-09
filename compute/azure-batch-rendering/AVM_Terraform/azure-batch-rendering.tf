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

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_container" "inputs" {
  name                  = "inputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "outputs" {
  name                  = "outputs"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "standard"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

module "batch_main" {
  source  = "Azure/avm-res-batch-batchaccount/azurerm"
  version = "0.3.0"

  name                                = "batch${var.project_name}${local.resource_suffix}"
  resource_group_name                 = azurerm_resource_group.main.name
  location                            = azurerm_resource_group.main.location
  storage_account_id                  = azurerm_storage_account.main.id
  storage_account_authentication_mode = "StorageKeys"
  pool_allocation_mode                = "BatchService"
  tags                                = local.common_tags
  identity                            = [{ type = "SystemAssigned" }]
  enable_telemetry                    = var.enable_avm_telemetry
}

resource "azurerm_batch_pool" "render" {
  name                = "render-pool"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = nonsensitive(module.batch_main.resource.name)
  display_name        = "HPC Rendering Pool"
  vm_size             = var.render_vm_size
  node_agent_sku_id   = "batch.node.ubuntu 22.04"

  fixed_scale {
    target_dedicated_nodes    = var.render_node_count
    target_low_priority_nodes = var.render_spot_node_count
  }

  storage_image_reference {
    publisher = "canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  start_task {
    command_line     = "/bin/bash -c 'apt-get update && apt-get install -y blender'"
    wait_for_success = true
    user_identity {
      auto_user {
        elevation_level = "Admin"
        scope           = "Pool"
      }
    }
  }
}

resource "azurerm_batch_pool" "render_spot" {
  name                = "render-spot-pool"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = nonsensitive(module.batch_main.resource.name)
  display_name        = "HPC Rendering Spot Pool"
  vm_size             = var.render_vm_size
  node_agent_sku_id   = "batch.node.ubuntu 22.04"

  fixed_scale {
    target_dedicated_nodes    = 0
    target_low_priority_nodes = var.spot_pool_max_nodes
  }

  storage_image_reference {
    publisher = "canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  start_task {
    command_line     = "/bin/bash -c 'apt-get update && apt-get install -y blender'"
    wait_for_success = true
    user_identity {
      auto_user {
        elevation_level = "Admin"
        scope           = "Pool"
      }
    }
  }
}
