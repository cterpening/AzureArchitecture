# Azure Batch Pool
resource "azurerm_batch_pool" "main" {
  name                = local.batch_pool_name
  resource_group_name = azurerm_resource_group.main.name
  account_name        = nonsensitive(module.batch_main.resource.name)
  display_name        = "Batch Pool - ${var.environment}"
  vm_size             = var.batch_pool_vm_size
  node_agent_sku_id   = coalesce(var.batch_pool_node_agent_sku, var.batch_pool_os_type == "linux" ? "batch.node.ubuntu 24.04" : "batch.node.windows amd64")

  # Storage configuration
  storage_image_reference {
    publisher = var.batch_pool_os_type == "linux" ? "Canonical" : "MicrosoftWindowsServer"
    offer     = var.batch_pool_os_type == "linux" ? "ubuntu-24_04-lts" : "WindowsServer"
    sku       = var.batch_pool_os_type == "linux" ? "server" : "2022-datacenter"
    version   = "latest"
  }

  # Auto-scale or fixed scale configuration
  dynamic "auto_scale" {
    for_each = var.enable_auto_scale ? [1] : []
    content {
      evaluation_interval = var.auto_scale_evaluation_interval
      formula             = local.autoscale_formula
    }
  }

  dynamic "fixed_scale" {
    for_each = var.enable_auto_scale ? [] : [1]
    content {
      target_dedicated_nodes    = var.batch_pool_fixed_node_count
      target_low_priority_nodes = var.batch_pool_low_priority_node_count
      resize_timeout            = "PT15M"
    }
  }

  # Start task configuration
  dynamic "start_task" {
    for_each = var.enable_start_task ? [1] : []
    content {
      command_line = coalesce(var.start_task_command, var.batch_pool_os_type == "linux" ?
      "/bin/bash -c 'apt-get update && apt-get install -y python3 python3-pip'" : "cmd /c echo Starting node setup")
      wait_for_success = true

      user_identity {
        auto_user {
          elevation_level = "Admin"
          scope           = "Pool"
        }
      }
    }
  }

  # Network configuration
  dynamic "network_configuration" {
    for_each = var.enable_vnet_integration ? [1] : []
    content {
      subnet_id = azurerm_subnet.batch[0].id

      endpoint_configuration {
        name                = "batch-endpoint"
        protocol            = "TCP"
        backend_port        = 80
        frontend_port_range = "80-80"

        network_security_group_rules {
          priority              = 100
          access                = "Allow"
          source_address_prefix = "*"
        }
      }
    }
  }

  # Container configuration (if enabled)
  dynamic "container_configuration" {
    for_each = var.enable_container_registry ? [1] : []
    content {
      type = "DockerCompatible"

      container_registries {
        registry_server = azapi_resource.registry[0].output.properties.loginServer
        user_name       = data.azapi_resource_action.registry_credentials[0].sensitive_output.username
        password        = data.azapi_resource_action.registry_credentials[0].sensitive_output.passwords[0].value
      }
    }
  }

  # Identity configuration
  identity {
    type         = "UserAssigned"
    identity_ids = concat([azurerm_user_assigned_identity.batch_pool.id], azurerm_user_assigned_identity.ledger[*].id)
  }

  depends_on = [
    module.batch_main,
    azurerm_subnet.batch
  ]
}

# User Assigned Identity for Batch Pool
resource "azurerm_user_assigned_identity" "batch_pool" {
  name                = "id-batch-pool-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  tags                = local.common_tags
}
