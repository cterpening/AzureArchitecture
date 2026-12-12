mock_provider "azurerm" {}
mock_provider "time" {}
mock_provider "random" {}
mock_provider "azapi" {
  mock_data "azapi_client_config" { defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" } }
}

variables {
  aix_case_reader = {
    app_subnet_id  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/app/subnets/clients"
    reader_ipv4    = "10.40.2.5", importer_ipv4 = "10.40.2.8", image_version = "9.0.2022090613"
    ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQCrHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0d"
  }
}

run "disabled" {
  command = plan
  variables { aix_case_reader = null }
  assert {
    condition     = length(azurerm_linux_virtual_machine.reader) == 0 && length(azurerm_network_interface.reader) == 0 && length(azurerm_netapp_volume.documents) == 0
    error_message = "A default plan must not allocate migration resources."
  }
}
run "enabled" {
  command = plan
  assert {
    condition = (
      azurerm_linux_virtual_machine.reader[0].source_image_reference[0].sku == "9-lvm-gen2" &&
      azurerm_linux_virtual_machine.reader[0].source_image_reference[0].version == var.aix_case_reader.image_version &&
      azurerm_linux_virtual_machine.reader[0].identity[0].type == "SystemAssigned" &&
      azurerm_linux_virtual_machine.reader[0].disable_password_authentication &&
      azurerm_linux_virtual_machine.reader[0].secure_boot_enabled && azurerm_linux_virtual_machine.reader[0].vtpm_enabled &&
      azurerm_network_interface.reader[0].ip_configuration[0].private_ip_address == var.aix_case_reader.reader_ipv4 &&
      azurerm_network_interface.reader[0].ip_configuration[0].public_ip_address_id == null &&
      alltrue([for rule in azurerm_netapp_volume.documents[0].export_policy_rule :
        rule.allowed_clients == toset([rule.rule_index == 1 ? "${var.aix_case_reader.importer_ipv4}/32" : "${var.aix_case_reader.reader_ipv4}/32"]) &&
        rule.unix_read_write == (rule.rule_index == 1) && rule.unix_read_only == (rule.rule_index == 2) && !rule.root_access_enabled
      ]) && length(azurerm_netapp_volume.documents[0].export_policy_rule) == 2
    )
    error_message = "Enable the case document target once."
  }
}
run "same_host" {
  command = plan
  variables { aix_case_reader = merge(var.aix_case_reader, { reader_ipv4 = var.aix_case_reader.importer_ipv4 }) }
  expect_failures = [var.aix_case_reader]
}

run "importer_bootstrap" {
  command = plan
  variables { aix_case_reader = merge(var.aix_case_reader, { bootstrap_importer_root = true }) }
  assert {
    condition = alltrue([for rule in azurerm_netapp_volume.documents[0].export_policy_rule :
    rule.root_access_enabled == (rule.rule_index == 1)])
    error_message = "Only the single importer may initialize POSIX ownership."
  }
}

run "reject_unversioned_image" {
  command = plan
  variables { aix_case_reader = merge(var.aix_case_reader, { image_version = "latest" }) }
  expect_failures = [var.aix_case_reader]
}
