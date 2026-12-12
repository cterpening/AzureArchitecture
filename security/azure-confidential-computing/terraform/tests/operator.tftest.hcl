mock_provider "azurerm" {}
run "unselected" {
  command = plan
  variables { admin_password = "Mock-Test-Only-123!" }
  assert {
    condition     = length(azurerm_resource_group_template_deployment.operator) == 0 && length(azurerm_network_security_group.operator) == 0 && !azurerm_linux_virtual_machine.sgx.disable_password_authentication
    error_message = "The default profile must retain its existing login contract."
  }
}
run "operator_path" {
  command = plan
  variables {
    operator_access = {
      group_id             = "00000000-0000-0000-0000-000000000002"
      workspace_id         = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ops/providers/Microsoft.OperationalInsights/workspaces/pilot"
      bootstrap_public_key = trimspace(file("../../../scripts/fixtures/terraform-test.pub"))
    }
  }
  assert {
    condition     = azurerm_linux_virtual_machine.sgx.disable_password_authentication && length(azurerm_linux_virtual_machine.sgx.admin_ssh_key) == 1 && azurerm_linux_virtual_machine.sgx.admin_password == null && azurerm_network_interface.main.ip_configuration[0].public_ip_address_id == null
    error_message = "The enrolled guest must be private and use key authentication."
  }
  assert {
    condition     = length(azurerm_network_interface_security_group_association.operator) == 1 && length([for rule in azurerm_network_security_group.operator[0].security_rule : rule if rule.priority == 100 && rule.source_address_prefix == "10.0.2.0/26" && rule.destination_port_range == "22" && rule.access == "Allow"]) == 1 && length([for rule in azurerm_network_security_group.operator[0].security_rule : rule if rule.priority == 110 && rule.access == "Deny" && rule.source_address_prefix == "*"]) == 1
    error_message = "Only Bastion may initiate SSH to this NIC."
  }
  assert {
    condition     = length(azurerm_resource_group_template_deployment.operator) == 1 && length([for r in jsondecode(azurerm_resource_group_template_deployment.operator[0].template_content).resources : r if r.type == "Microsoft.Insights/dataCollectionRuleAssociations"]) == 1
    error_message = "Connect the guest monitoring rule to the VM."
  }
}
run "missing_login" {
  command         = plan
  expect_failures = [azurerm_linux_virtual_machine.sgx]
}
