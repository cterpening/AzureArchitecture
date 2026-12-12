mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    defaults = {
      id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/cloud"
      name     = "cloud"
      location = "eastus2"
    }
  }
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
variables {
  resource_group_name      = "cloud"
  windows_365_principal_id = "00000000-0000-0000-0000-000000000002"
}
run "dedicated_subnet_and_rbac" {
  command = plan
  assert {
    condition = (
      azurerm_subnet.cloud.address_prefixes == tolist(["10.42.1.0/24"]) &&
      !azurerm_subnet.cloud.default_outbound_access_enabled &&
      azurerm_public_ip.egress.sku == "Standard" &&
      azurerm_nat_gateway.egress.sku_name == "Standard" &&
      length(azurerm_role_assignment.windows_365) == 3 &&
      azurerm_role_assignment.windows_365["reader"].scope == "/subscriptions/00000000-0000-0000-0000-000000000001" &&
      azurerm_role_assignment.windows_365["nics"].role_definition_name == "Windows 365 Network Interface Contributor" &&
      azurerm_role_assignment.windows_365["network"].role_definition_name == "Windows 365 Network User"
    )
    error_message = "Require an explicit egress path and scoped Windows 365 roles."
  }
}
run "existing_reader_and_custom_dns" {
  command = plan
  variables {
    assign_subscription_reader = false
    dns_servers                = ["10.42.0.4"]
  }
  assert {
    condition     = length(azurerm_role_assignment.windows_365) == 2 && contains(azurerm_virtual_network.cloud.dns_servers, "10.42.0.4")
    error_message = "Reuse an existing subscription reader and honor the supplied DNS."
  }
}
