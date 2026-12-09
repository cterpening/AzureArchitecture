mock_provider "azapi" {}
mock_provider "azurerm" {}
mock_provider "random" {}
variables {
  project_name    = "privatevm"
  resource_suffix = "demo01"
}
run "network_only" {
  command = plan
  assert {
    condition = (length(azurerm_monitor_diagnostic_setting.windows_bastion) == 0 && length(azurerm_windows_virtual_machine.private) == 0 && length(azurerm_network_interface.windows) == 0 &&
      length(azurerm_managed_disk.windows_data) == 0 && length(azurerm_network_security_group.windows) == 0 &&
      azurerm_storage_account.flow_logs.name == "stflowprivatevmdemo01" &&
    output.windows_vm_name == null && azurerm_subnet.bastion.address_prefixes[0] == "10.0.255.0/26")
    error_message = "The default retains the network-only deployment."
  }
}
run "private_windows_server" {
  command = plan
  variables {
    enable_windows_vm      = true
    windows_admin_password = format("Aa!%s", sha256("local mock plan with no Azure access"))
    bastion_subnet_prefix  = "10.0.254.0/26"
    windows_image_version  = "1.2.3"
  }
  assert {
    condition = (azurerm_windows_virtual_machine.private[0].source_image_reference[0].sku == "2025-datacenter-azure-edition" &&
      azurerm_windows_virtual_machine.private[0].source_image_reference[0].version == "1.2.3" &&
      azurerm_windows_virtual_machine.private[0].secure_boot_enabled && azurerm_windows_virtual_machine.private[0].vtpm_enabled &&
      azurerm_windows_virtual_machine.private[0].identity[0].type == "SystemAssigned" &&
      length(azurerm_windows_virtual_machine.private[0].boot_diagnostics) == 1 &&
      azurerm_windows_virtual_machine.private[0].os_disk[0].storage_account_type == "Premium_LRS" &&
      azurerm_managed_disk.windows_data[0].disk_size_gb == 32 && azurerm_virtual_machine_data_disk_attachment.windows[0].lun == 0 &&
    azurerm_managed_disk.windows_data[0].zone == azurerm_windows_virtual_machine.private[0].zone)
    error_message = "Verify the Windows image, trusted launch, identity, diagnostics and separate persistent data disk."
  }
  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.windows_bastion[0].enabled_log).category == "BastionAuditLogs"
    error_message = "Collect Bastion session audit events when monitoring the Windows workload."
  }
  assert {
    condition = (length(azurerm_network_interface_security_group_association.windows) == 1 &&
      azurerm_network_interface.windows[0].ip_configuration[0].public_ip_address_id == null &&
      length([for rule in azurerm_network_security_group.windows[0].security_rule : rule if rule.name == "AllowBastionRdp" &&
        rule.access == "Allow" && rule.protocol == "Tcp" && rule.destination_port_range == "3389" &&
      rule.source_address_prefix == var.bastion_subnet_prefix && rule.priority == 100]) == 1 &&
      length([for rule in azurerm_network_security_group.windows[0].security_rule : rule if rule.name == "DenyOtherInbound" &&
    rule.access == "Deny" && rule.source_address_prefix == "*" && rule.destination_port_range == "*" && rule.priority == 110]) == 1)
    error_message = "Only Bastion can initiate an inbound connection to the VM NIC."
  }
}
run "missing_windows_secret" {
  command = plan
  variables { enable_windows_vm = true }
  expect_failures = [azurerm_windows_virtual_machine.private[0]]
}
run "short_windows_secret" {
  command = plan
  variables { windows_admin_password = "short" }
  expect_failures = [var.windows_admin_password]
}

run "long_storage_name" {
  command = plan
  variables { resource_suffix = "longsuffix12345" }
  assert {
    condition     = can(regex("^[a-z0-9]{3,24}$", azurerm_storage_account.flow_logs.name))
    error_message = "Long explicit suffixes must yield a legal flow-log storage account name."
  }
}
