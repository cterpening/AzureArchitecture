mock_provider "azurerm" {}

override_resource {
  target          = azurerm_storage_account.media
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit/providers/Microsoft.Storage/storageAccounts/stvitest" }
}
override_resource {
  target          = azurerm_resource_group_template_deployment.video_indexer
  override_during = plan
  values          = { output_content = "{\"principalId\":{\"type\":\"String\",\"value\":\"00000000-0000-0000-0000-000000000123\"}}" }
}

override_resource {
  target          = azurerm_resource_group.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit" }
}
override_resource {
  target          = azurerm_log_analytics_workspace.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-audit/providers/Microsoft.OperationalInsights/workspaces/audit" }
}

run "diagnostics_on" {
  command = plan
  variables { log_retention_days = 60 }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 60 &&
      azurerm_monitor_diagnostic_setting.main[0].log_analytics_workspace_id == azurerm_log_analytics_workspace.main[0].id
    )
    error_message = "Send Video Indexer logs to the workspace with the configured retention."
  }
  assert {
    condition = (
      azurerm_monitor_diagnostic_setting.main[0].target_resource_id == format("%s/providers/Microsoft.VideoIndexer/accounts/%s",
        azurerm_resource_group.main.id,
        jsondecode(azurerm_resource_group_template_deployment.video_indexer.parameters_content).accountName.value
      ) &&
      toset([for item in azurerm_monitor_diagnostic_setting.main[0].enabled_log : item.category]) == toset(["Audit", "IndexingLogs"]) &&
      length(azurerm_monitor_diagnostic_setting.main[0].enabled_metric) == 0
    )
    error_message = "Route both supported log categories from the deployed Video Indexer account."
  }
  assert {
    condition = (
      length(azurerm_storage_account.media) == 1 &&
      azurerm_storage_account.media[0].account_kind == "StorageV2" && azurerm_storage_account.media[0].account_tier == "Standard" &&
      jsondecode(azurerm_resource_group_template_deployment.video_indexer.parameters_content).storageAccountId.value == azurerm_storage_account.media[0].id &&
      azurerm_role_assignment.media.scope == azurerm_storage_account.media[0].id &&
      azurerm_role_assignment.media.principal_id == "00000000-0000-0000-0000-000000000123" &&
      azurerm_role_assignment.media.role_definition_name == "Storage Blob Data Contributor" && azurerm_role_assignment.media.skip_service_principal_aad_check
    )
    error_message = "Use the created StorageV2 account for media and grant its Blob Data Contributor role to the account identity."
  }
  assert {
    condition = (
      one(jsondecode(azurerm_resource_group_template_deployment.video_indexer.template_content).resources).type == "Microsoft.VideoIndexer/accounts" &&
      one(jsondecode(azurerm_resource_group_template_deployment.video_indexer.template_content).resources).name == "[parameters('accountName')]" &&
      one(jsondecode(azurerm_resource_group_template_deployment.video_indexer.template_content).resources).properties.storageServices.resourceId == "[parameters('storageAccountId')]" &&
      one(jsondecode(azurerm_resource_group_template_deployment.video_indexer.template_content).resources).identity.type == "SystemAssigned" &&
      jsondecode(azurerm_resource_group_template_deployment.video_indexer.template_content).outputs.principalId.value == "[reference(resourceId('Microsoft.VideoIndexer/accounts', parameters('accountName')), '2024-01-01', 'Full').identity.principalId]"
    )
    error_message = "The account template must connect the storage parameter and return the system-assigned identity."
  }
}

run "diagnostics_off" {
  command = plan
  variables {
    enable_monitoring           = false
    existing_storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/existing/providers/Microsoft.Storage/storageAccounts/previousmedia"
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Opting out of monitoring must omit the workspace and diagnostic setting."
  }
  assert {
    condition = (
      length(azurerm_storage_account.media) == 0 &&
      azurerm_role_assignment.media.scope == var.existing_storage_account_id &&
      jsondecode(azurerm_resource_group_template_deployment.video_indexer.parameters_content).storageAccountId.value == var.existing_storage_account_id
    )
    error_message = "An existing account retains the media and access grant independently of diagnostics."
  }
}
