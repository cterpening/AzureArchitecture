mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000002", object_id = "00000000-0000-0000-0000-000000000003" }
  }
}
mock_provider "random" {}

variables {
  project_name    = "filetest"
  resource_suffix = "demo"
}

run "baseline" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.private_upload) == 0 && azurerm_iothub.main.file_upload[0].container_name == "device-uploads"
    error_message = "The original upload path must work with the profile omitted."
  }
}

run "stage" {
  command = plan
  variables {
    private_upload = {
      storage_name          = "deviceuploadsabc"
      virtual_network_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/iot"
      endpoint_subnet_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/iot/subnets/endpoints"
      gateway_subnet_id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/iot/subnets/ingress"
      gateway_host          = "uploads.example.net"
      gateway_identity_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.ManagedIdentity/userAssignedIdentities/ingress"
      certificate_secret_id = "https://certvault.vault.azure.net/secrets/iot-ingress"
      activate              = false
    }
  }
  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.private_upload) == 1 &&
      azurerm_iothub.main.identity[0].type == "SystemAssigned" &&
      azurerm_iothub.main.file_upload[0].authentication_type == "keyBased" &&
      azurerm_iothub.main.file_upload[0].container_name == "device-uploads" &&
      azurerm_iothub.main.file_upload[0].sas_ttl == "PT1H" &&
      azurerm_iothub.main.file_upload[0].notifications
    )
    error_message = "Private upload identity, grant and cutover settings must match the deployment phase."
  }
}

run "activate" {
  command = plan
  variables {
    private_upload = {
      storage_name          = "deviceuploadsabc"
      virtual_network_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/iot"
      endpoint_subnet_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/iot/subnets/endpoints"
      gateway_subnet_id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/iot/subnets/ingress"
      gateway_host          = "uploads.example.net"
      gateway_identity_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.ManagedIdentity/userAssignedIdentities/ingress"
      certificate_secret_id = "https://certvault.vault.azure.net/secrets/iot-ingress"
      activate              = true
    }
  }
  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.private_upload) == 1 &&
      azurerm_iothub.main.identity[0].type == "SystemAssigned" &&
      azurerm_iothub.main.file_upload[0].authentication_type == "identityBased" &&
      azurerm_iothub.main.file_upload[0].container_name == "uploads" &&
      azurerm_iothub.main.file_upload[0].sas_ttl == "PT15M" &&
      azurerm_iothub.main.file_upload[0].notifications
    )
    error_message = "Private upload identity, grant and cutover settings must match the deployment phase."
  }
}
