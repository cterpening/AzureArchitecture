mock_provider "azapi" {
  mock_resource "azapi_resource" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.ContainerService/managedClusters/aks-test", output = { properties = { oidcIssuerProfile = { issuerURL = "https://issuer.example.test/" }, identityProfile = { kubeletidentity = { objectId = "00000000-0000-0000-0000-000000000004", clientId = "00000000-0000-0000-0000-000000000005" } }, addonProfiles = { azureKeyvaultSecretsProvider = { identity = { objectId = "00000000-0000-0000-0000-000000000006", clientId = "00000000-0000-0000-0000-000000000007", resourceId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/kv" } } } } } }
  }
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test", location = "eastus2" }
  }

  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}

override_resource {
  target          = azurerm_subnet.aks_nodes
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/aks-nodes" }
}

override_resource {
  target          = azurerm_subnet.aks_pods
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/aks-pods" }
}

override_resource {
  target          = azurerm_subnet.firewall
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/firewall" }
}

override_resource {
  target          = azurerm_subnet.firewall_mgmt
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/firewall-mgmt" }
}

variables {
  project_name    = "avmtest"
  resource_suffix = "avm01"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.cluster_main.name == local.aks_cluster_name
    error_message = "The cluster_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.cluster_main.name == local.aks_cluster_name
    error_message = "The cluster_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
