mock_provider "azapi" {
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

run "ledger_data_access" {
  command = plan
  variables { enable_mainframe_batch = true }
  override_resource {
    target          = azurerm_user_assigned_identity.ledger[0]
    override_during = plan
    values = {
      id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-worker/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ledger"
      client_id = "00000000-0000-0000-0000-000000000002", principal_id = "00000000-0000-0000-0000-000000000003"
    }
  }
  override_resource {
    target          = azurerm_user_assigned_identity.batch_pool
    override_during = plan
    values = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-worker/providers/Microsoft.ManagedIdentity/userAssignedIdentities/initial"
      principal_id = "00000000-0000-0000-0000-000000000004"
    }
  }
  assert {
    condition = (
      contains(one(azurerm_batch_pool.main.identity).identity_ids, azurerm_user_assigned_identity.ledger[0].id) &&
      contains(one(azurerm_batch_pool.main.identity).identity_ids, azurerm_user_assigned_identity.batch_pool.id) &&
      length(azurerm_storage_container.ledger) == 2 &&
      azurerm_role_assignment.ledger["ledger-input"].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.ledger["ledger-control"].role_definition_name == "Storage Blob Data Contributor" &&
      alltrue([for grant in azurerm_role_assignment.ledger : grant.principal_id == azurerm_user_assigned_identity.ledger[0].principal_id])
    )
    error_message = "Bind the worker identity to the pool and provide container-scoped input and control access."
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.batch_main.resource.pool_allocation_mode == var.batch_pool_allocation_mode && module.batch_main.resource.storage_account_authentication_mode == "StorageKeys"
    error_message = "The batch_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring         = false
    enable_avm_telemetry      = true
    enable_container_registry = true
    container_registry_sku    = "Premium"
    allowed_ip_ranges         = ["192.0.2.1/32"]
  }
  assert {
    condition     = module.batch_main.resource.pool_allocation_mode == var.batch_pool_allocation_mode && module.batch_main.resource.storage_account_authentication_mode == "StorageKeys"
    error_message = "The batch_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
