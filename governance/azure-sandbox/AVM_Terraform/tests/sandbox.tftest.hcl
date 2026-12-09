mock_provider "time" {}
mock_provider "random" {}
mock_provider "azapi" {}
mock_provider "azurerm" {}
run "shared_only" {
  command = plan
  assert {
    condition = (
      contains(azurerm_virtual_network.shared.address_space, "10.1.0.0/16") && azurerm_subnet.bastion.address_prefixes[0] == "10.1.0.0/26" &&
      length(azurerm_virtual_network.app) == 0 && length(azurerm_bastion_host.shared) == 0 &&
      length(azurerm_public_ip.bastion) == 0 && length(azurerm_linux_virtual_machine.jump) == 0 &&
      length(module.nat_workload) == 0 && length(azurerm_managed_disk.data) == 0 &&
      length(azurerm_monitor_diagnostic_setting.shared) == 1 && length(azurerm_role_assignment.operator) == 0
    )
    error_message = "The default should provision only shared networking and its monitoring."
  }
}
run "peered_application_network" {
  command = plan
  variables {
    network_slot      = 63
    enable_monitoring = false
    modules           = { application_network = true }
  }
  assert {
    condition = (
      contains(azurerm_virtual_network.shared.address_space, "10.253.0.0/16") &&
      contains(azurerm_virtual_network.app[0].address_space, "10.254.0.0/16") &&
      azurerm_subnet.workload[0].address_prefixes[0] == "10.254.1.0/24" &&
      !azurerm_subnet.workload[0].default_outbound_access_enabled &&
      azurerm_virtual_network_peering.app_to_shared[0].allow_virtual_network_access &&
      !azurerm_virtual_network_peering.shared_to_app[0].allow_forwarded_traffic &&
      length(azurerm_network_security_group.app[0].security_rule) == 1 &&
      length(azurerm_log_analytics_workspace.sandbox) == 0
    )
    error_message = "The network-only profile should peer isolated subnets and omit optional compute and audit resources."
  }
}
run "private_jump" {
  command = plan
  variables {
    modules = {
      application_network = true
      bastion             = true
      linux_jumpbox       = true
      ssh_public_key      = file("tests/fixture.pub")
      operator_group_id   = "00000000-0000-0000-0000-000000000001"
    }
  }
  assert {
    condition = (
      azurerm_bastion_host.shared[0].sku == "Standard" && azurerm_bastion_host.shared[0].tunneling_enabled &&
      azurerm_linux_virtual_machine.jump[0].disable_password_authentication && azurerm_linux_virtual_machine.jump[0].secure_boot_enabled &&
      azurerm_linux_virtual_machine.jump[0].vtpm_enabled && azurerm_linux_virtual_machine.jump[0].identity[0].type == "SystemAssigned" &&
      azurerm_network_interface.linux[0].ip_configuration[0].public_ip_address_id == null &&
      length(azurerm_role_assignment.operator) == 4 &&
      alltrue([for r in azurerm_role_assignment.operator : r.role_definition_name == "Reader" && r.principal_type == "Group"]) &&
      one(azurerm_monitor_diagnostic_setting.bastion[0].enabled_log).category == "BastionAuditLogs" &&
      length([for r in azurerm_network_security_group.app[0].security_rule : r if r.access == "Allow" && r.source_address_prefix == "10.1.0.0/26" && r.destination_address_prefix == "10.2.1.0/24" && r.destination_port_range == "22"]) == 1
    )
    error_message = "The jump host must be private, SSH-key-only and accessible from the shared Bastion subnet."
  }
}
run "reject_jump_without_management" {
  command = plan
  variables {
    modules = { application_network = true, linux_jumpbox = true, ssh_public_key = file("tests/fixture.pub") }
  }
  expect_failures = [var.modules]
}
run "reject_bastion_without_application" {
  command = plan
  variables { modules = { bastion = true } }
  expect_failures = [var.modules]
}
run "reject_password_like_key" {
  command = plan
  variables { modules = { application_network = true, bastion = true, linux_jumpbox = true, ssh_public_key = "not-a-public-key" } }
  expect_failures = [var.modules]
}
run "reject_outside_block" {
  command = plan
  variables { network_slot = 64 }
  expect_failures = [var.network_slot]
}

run "staged_management" {
  command = plan
  variables { modules = { application_network = true, bastion = true } }
  assert {
    condition = (
      length(azurerm_bastion_host.shared) == 1 && length(azurerm_public_ip.bastion) == 1 &&
      length(azurerm_linux_virtual_machine.jump) == 0 && length(azurerm_role_assignment.operator) == 0
    )
    error_message = "A staged Bastion must not create a VM or any operator role assignments."
  }
}
run "reject_operator_without_vm" {
  command = plan
  variables { modules = { operator_group_id = "00000000-0000-0000-0000-000000000001" } }
  expect_failures = [var.modules]
}

run "linux_workload" {
  command = plan
  variables {
    modules = {
      application_network = true
      bastion             = true
      linux_jumpbox       = true
      linux_workload      = true
      ssh_public_key      = file("tests/fixture.pub")
    }
  }
  assert {
    condition = (
      azurerm_public_ip.egress[0].allocation_method == "Static" &&
      module.nat_workload[0].resource.body.sku.name == "Standard" &&
      length(module.nat_workload[0].resource.body.properties.publicIpAddresses) == 1 && length(azurerm_subnet_nat_gateway_association.workload) == 1 &&
      !azurerm_subnet.workload[0].default_outbound_access_enabled &&
      azurerm_network_interface.linux[0].ip_configuration[0].public_ip_address_id == null &&
      azurerm_managed_disk.data[0].storage_account_type == "Premium_LRS" && azurerm_managed_disk.data[0].disk_size_gb == 32 &&
      azurerm_virtual_machine_data_disk_attachment.data[0].lun == 0
    )
    error_message = "The workload requires explicit NAT egress, a private NIC and a separate 32 GiB managed disk at LUN 0."
  }
}

run "reject_workload_without_vm" {
  command = plan
  variables { modules = { linux_workload = true } }
  expect_failures = [var.modules]
}
