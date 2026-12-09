override_resource {
  target          = module.cluster_primary.azapi_resource.this
  override_during = plan
  values = {
    id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.ContainerService/managedClusters/aks-primary"
    output = { properties = { identityProfile = { kubeletidentity = { objectId = "00000000-0000-0000-0000-000000000004" } } } }
  }
}
override_resource {
  target          = module.cluster_secondary.azapi_resource.this
  override_during = plan
  values = {
    id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.ContainerService/managedClusters/aks-secondary"
    output = { properties = { identityProfile = { kubeletidentity = { objectId = "00000000-0000-0000-0000-000000000004" } } } }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults        = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}

variables {
  resource_suffix = "abc89"
  project_name    = "avmtest"
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      module.cluster_primary.name == "aks-${var.project_name}-primary-${local.resource_suffix}" &&
      module.cluster_secondary.name == "aks-${var.project_name}-secondary-${local.resource_suffix}" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true

  }
  assert {
    condition = (
      module.cluster_primary.name == "aks-${var.project_name}-primary-${local.resource_suffix}" &&
      module.cluster_secondary.name == "aks-${var.project_name}-secondary-${local.resource_suffix}" &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}
