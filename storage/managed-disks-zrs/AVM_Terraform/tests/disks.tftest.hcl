mock_provider "azurerm" {}
mock_provider "random" {}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}

run "default_zrs_disks" {
  command = plan

  assert {
    condition = keys(module.disk) == ["data", "os"] && alltrue([for role, capacity in { os = 128, data = 512 } :
      module.disk[role].resource.name == "disk-${role}-zrs-dev" &&
      module.disk[role].resource.disk_size_gb == capacity &&
      module.disk[role].resource.storage_account_type == "Premium_ZRS" &&
      module.disk[role].resource.create_option == "Empty" &&
      module.disk[role].resource.zone == null &&
      module.disk[role].resource.resource_group_name == "rg-managed-disks-zrs-dev" &&
      module.disk[role].resource.location == "eastus2" &&
      module.disk[role].resource.tags["Owner"] == "platform-team@example.com" &&
      module.disk[role].resource.network_access_policy == "AllowAll" &&
      module.disk[role].resource.public_network_access_enabled
    ])
    error_message = "Each empty Premium_ZRS disk must preserve its role, capacity, location, tags and export policy with no pinned availability zone."
  }

  assert {
    condition = (
      length(azurerm_user_assigned_identity.main) == 1 &&
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 30
    )
    error_message = "Default monitoring must create an identity and a 30-day workspace."
  }
}

run "monitoring_off_custom_disks" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
    environment          = "stage"
    location             = "westeurope"
    owner                = "storage-team"
  }

  assert {
    condition = (
      length(azurerm_user_assigned_identity.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      keys(module.disk) == ["data", "os"] && alltrue([for role, disk in module.disk :
        disk.resource.name == "disk-${role}-zrs-stage" && disk.resource.location == "westeurope" &&
        disk.resource.tags["Owner"] == "storage-team" && disk.resource.tags["Environment"] == "stage"
      ])
    )
    error_message = "Turning off monitoring must leave both named disks in the selected region and omit the workspace and identity."
  }
}

run "workspace_retention" {
  command = plan
  variables { log_retention_days = 60 }

  assert {
    condition     = azurerm_log_analytics_workspace.main[0].retention_in_days == 60
    error_message = "The workspace must use the requested retention."
  }
}
