mock_provider "azapi" {}
mock_provider "azurerm" {}

override_resource {
  target          = azapi_resource.storage
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/quantumjobexample"
  }
}
override_resource {
  target          = azapi_resource.workspace
  override_during = plan
  values = {
    id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Quantum/workspaces/qw-quantumapp-dev"
    output = "{\"identity\":{\"principalId\":\"00000000-0000-0000-0000-000000000011\"}}"
  }
}

variables {
  storage_account_name = "quantumjobexample"
  provider_sku         = "pay-as-you-go-cred"
}

run "workspace_with_dedicated_job_storage" {
  command = plan
  assert {
    condition = (
      jsondecode(azapi_resource.workspace.body).properties.workspaceKind == "V1" &&
      !jsondecode(azapi_resource.workspace.body).properties.apiKeyEnabled &&
      jsondecode(azapi_resource.workspace.body).properties.storageAccount == azapi_resource.storage.id &&
      jsondecode(azapi_resource.workspace.body).properties["providers"] == [{ providerId = "ionq", providerSku = var.provider_sku }] &&
      one(azapi_resource.workspace.identity).type == "SystemAssigned"
    )
    error_message = "A managed-identity Quantum workspace must link the dedicated storage account and approved IonQ provider."
  }
  assert {
    condition = (
      !jsondecode(azapi_resource.storage.body).properties.allowSharedKeyAccess &&
      !jsondecode(azapi_resource.storage.body).properties.allowBlobPublicAccess &&
      jsondecode(azapi_resource.storage.body).properties.supportsHttpsTrafficOnly &&
      jsondecode(azapi_resource.storage.body).properties.minimumTlsVersion == "TLS1_2" &&
      jsondecode(azapi_resource.storage.body).properties.publicNetworkAccess == "Enabled"
    )
    error_message = "Quantum storage requires a reachable endpoint with TLS and identity-based access."
  }
  assert {
    condition = (
      toset(keys(azurerm_role_assignment.workspace_storage)) == toset(["Storage Account Contributor", "Storage Blob Data Contributor"]) &&
      alltrue([for role, grant in azurerm_role_assignment.workspace_storage :
        grant.scope == azapi_resource.storage.id && grant.role_definition_name == role && grant.principal_id == "00000000-0000-0000-0000-000000000011"
      ]) &&
      length(azurerm_role_assignment.submitter) == 0 &&
      length(azurerm_log_analytics_workspace.this) == 1 &&
      one(azurerm_monitor_diagnostic_setting.blobs).target_resource_id == "${azapi_resource.storage.id}/blobServices/default" &&
      toset([for log in one(azurerm_monitor_diagnostic_setting.blobs).enabled_log : log.category]) == toset(["StorageRead", "StorageWrite", "StorageDelete"])
    )
    error_message = "Workspace storage roles and blob diagnostics must use their dedicated scopes."
  }
}

run "submitter_with_monitoring_off" {
  command = plan
  variables {
    submitter_group_id = "00000000-0000-0000-0000-000000000022"
    enable_monitoring  = false
  }
  assert {
    condition = (
      one(azurerm_role_assignment.submitter).scope == azapi_resource.workspace.id &&
      one(azurerm_role_assignment.submitter).role_definition_name == "Quantum Workspace Data Contributor" &&
      one(azurerm_role_assignment.submitter).principal_id == var.submitter_group_id &&
      length(azurerm_monitor_diagnostic_setting.blobs) == 0 && length(azurerm_log_analytics_workspace.this) == 0
    )
    error_message = "The specified group needs workspace-scoped job access and monitoring must honor the toggle."
  }
}

run "reject_blank_offering" {
  command = plan
  variables {
    provider_sku = " "
  }
  expect_failures = [var.provider_sku]
}
