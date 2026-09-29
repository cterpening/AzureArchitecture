resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

resource "azurerm_iothub" "main" {
  name                = local.iothub_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags

  sku {
    name     = "S1"
    capacity = 1
  }
}

# Enable Defender for IoT on the IoT Hub using the security solution resource
resource "azurerm_iot_security_solution" "main" {
  name                = "security-${local.iothub_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  display_name        = "Defender for IoT — ${var.workload}"
  iothub_ids          = [azurerm_iothub.main.id]
  enabled             = true
  tags                = local.tags

  recommendations_enabled {
    acr_authentication               = true
    agent_send_unutilized_msg        = true
    baseline                         = true
    edge_hub_mem_optimize            = true
    edge_logging_option              = true
    inconsistent_module_settings     = true
    ip_filter_deny_all               = true
    ip_filter_permissive_rule        = true
    open_ports                       = true
    permissive_firewall_policy       = true
    permissive_input_firewall_rules  = true
    permissive_output_firewall_rules = true
    privileged_docker_options        = true
    shared_credentials               = true
    vulnerable_tls_cipher_suite      = true
  }
}
