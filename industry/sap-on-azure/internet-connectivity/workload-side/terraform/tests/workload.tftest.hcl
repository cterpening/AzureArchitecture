mock_provider "azurerm" {}
variables {
  site           = jsondecode(file("tests/audit.tfvars.json")).site
  ssh_public_key = jsondecode(file("tests/audit.tfvars.json")).ssh_public_key
}
run "private_sap_components" {
  command = plan
  assert {
    condition = (
      length(azurerm_linux_virtual_machine.sap) == 4 &&
      azurerm_linux_virtual_machine.sap["dispatcher1"].zone != azurerm_linux_virtual_machine.sap["dispatcher2"].zone &&
      alltrue([for name, vm in azurerm_linux_virtual_machine.sap : vm.source_image_id == var.site.gallery_image_ids[local.nodes[name].role] && vm.identity[0].type == "SystemAssigned" && vm.disable_password_authentication]) &&
      alltrue([for name, nic in azurerm_network_interface.sap : nic.ip_configuration[0].private_ip_address == local.nodes[name].ip && nic.ip_configuration[0].public_ip_address_id == null]) &&
      !azurerm_subnet.perimeter.default_outbound_access_enabled &&
      alltrue([for route in azurerm_route_table.perimeter.route : route.next_hop_in_ip_address == var.site.firewall_private_ip]) &&
      toset([for route in azurerm_route_table.perimeter.route : route.address_prefix]) == toset(["0.0.0.0/0", var.site.production_subnet_cidr]) &&
      length(azurerm_monitor_diagnostic_setting.vm) == 4
    )
    error_message = "Four private roles with pinned images and monitoring must use only the intended firewall and subnets."
  }
}
run "reject_misplaced_router" {
  command = plan
  variables { site = merge(jsondecode(file("tests/audit.tfvars.json")).site, { router_ip = "10.99.0.4" }) }
  expect_failures = [var.site]
}
run "reject_public_ingress" {
  command = plan
  variables { site = merge(jsondecode(file("tests/audit.tfvars.json")).site, { vendor_networks = ["0.0.0.0/0"] }) }
  expect_failures = [var.site]
}
run "reject_reserved_dispatcher" {
  command = plan
  variables { site = merge(jsondecode(file("tests/audit.tfvars.json")).site, { dispatchers = ["10.64.64.0", "10.64.64.33"] }) }
  expect_failures = [var.site]
}
