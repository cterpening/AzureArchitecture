mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
      object_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "random" {}
mock_provider "azapi" {}

run "default_linux_pool" {
  command = plan

  assert {
    condition = (
      strcontains(azurerm_batch_pool.main.auto_scale[0].formula, "ceil(avg($PendingTasks.GetSample(window)) / 4)") &&
      !strcontains(azurerm_batch_pool.main.auto_scale[0].formula, "$RunningTasks.GetSample") &&
      strcontains(azurerm_batch_pool.main.auto_scale[0].formula, "min(10, max(0, target))")
    )
    error_message = "Autoscaling should bound the average pending-task count without counting running tasks twice."
  }

  assert {
    condition = (
      azurerm_batch_pool.main.storage_image_reference[0].publisher == "Canonical" &&
      azurerm_batch_pool.main.storage_image_reference[0].offer == "ubuntu-24_04-lts" &&
      azurerm_batch_pool.main.storage_image_reference[0].sku == "server" &&
      azurerm_batch_pool.main.storage_image_reference[0].version == "latest" &&
      azurerm_batch_pool.main.node_agent_sku_id == "batch.node.ubuntu 24.04" &&
      startswith(azurerm_batch_pool.main.start_task[0].command_line, "/bin/bash ")
    )
    error_message = "The default pool needs the Ubuntu 24.04 image, matching Batch agent, and Linux startup command."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Monitoring is enabled by default."
  }
}

run "windows_pool_without_monitoring" {
  command = plan
  variables {
    batch_pool_os_type = "windows"
    enable_monitoring  = false
  }
  assert {
    condition = (
      azurerm_batch_pool.main.storage_image_reference[0].publisher == "MicrosoftWindowsServer" &&
      azurerm_batch_pool.main.storage_image_reference[0].offer == "WindowsServer" &&
      azurerm_batch_pool.main.storage_image_reference[0].sku == "2022-datacenter" &&
      azurerm_batch_pool.main.storage_image_reference[0].version == "latest" &&
      azurerm_batch_pool.main.node_agent_sku_id == "batch.node.windows amd64" &&
      startswith(azurerm_batch_pool.main.start_task[0].command_line, "cmd /c ")
    )
    error_message = "Selecting Windows must switch the image, Batch agent, and startup command together."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Opting out of monitoring must omit the workspace."
  }
}

run "registry_subnet_and_ip_rules" {
  command = plan

  variables {
    enable_container_registry = true
    enable_vnet_integration   = true
    allowed_ip_ranges         = ["192.0.2.0/24"]
  }

  assert {
    condition = (
      azapi_update_resource.registry_network_rules[0].body.properties.networkRuleSet.defaultAction == "Deny" &&
      length(azapi_update_resource.registry_network_rules[0].body.properties.networkRuleSet.virtualNetworkRules) == 1 &&
      azapi_update_resource.registry_network_rules[0].body.properties.networkRuleSet.ipRules[0].value == "192.0.2.0/24" &&
      contains([for endpoint in azurerm_subnet.batch[0].service_endpoint : endpoint.service], "Microsoft.ContainerRegistry")
    )
    error_message = "The restricted registry must keep the subnet allow rule, IP allowlist and Container Registry service endpoint."
  }
}
