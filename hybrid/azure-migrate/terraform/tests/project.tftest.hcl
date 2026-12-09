mock_provider "azurerm" {
  mock_resource "azurerm_storage_account" {
    override_during = plan
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-migrate-dev/providers/Microsoft.Storage/storageAccounts/sttest"
    }
  }
}

run "project_storage_and_tags" {
  command = plan
  variables {
    enable_utility_blob_logs = true
    additional_project_tags  = { Portfolio = "Migration", Environment = "other" }
  }
  assert {
    condition = (
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[0].properties.utilityStorageAccountId == azurerm_storage_account.this.id &&
      azurerm_monitor_diagnostic_setting.utility_blob[0].target_resource_id == "${azurerm_storage_account.this.id}/blobServices/default" &&
      toset([for entry in azurerm_monitor_diagnostic_setting.utility_blob[0].enabled_log : entry.category]) == toset(["StorageRead", "StorageWrite", "StorageDelete"]) &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[0].apiVersion == "2023-01-01" &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[1].scope == "[resourceId('Microsoft.Migrate/migrateProjects', 'migproject-migrate-dev')]" &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[1].properties.tags.Portfolio == "Migration" &&
      jsondecode(azurerm_resource_group_template_deployment.migrate_project.template_content).resources[1].properties.tags.Environment == "dev"
    )
    error_message = "The project must use the utility store and merge additional tags at the migration project scope."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring        = false
    enable_utility_blob_logs = true
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.utility_blob) == 0
    error_message = "The optional monitoring workspace must be absent."
  }
}
