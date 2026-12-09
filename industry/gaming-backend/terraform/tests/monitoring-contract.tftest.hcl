mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

mock_provider "random" {}

variables {
  project_name = "audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = azurerm_key_vault.main.rbac_authorization_enabled
    error_message = "The vault must honor the RBAC assignments for the deployer and game workloads."
  }

  assert {
    condition     = azurerm_kubernetes_cluster.main.node_provisioning_profile[0].mode == "Manual" && !azurerm_kubernetes_cluster.main.oidc_issuer_enabled
    error_message = "AKS must retain its configured system and game-server pools and keep its optional OIDC issuer disabled."
  }

  assert {
    condition = (
      one(azurerm_monitor_diagnostic_setting.aks[0].enabled_metric).category == "AllMetrics" &&
      one(azurerm_monitor_diagnostic_setting.cosmos[0].enabled_metric).category == "Requests"
    )
    error_message = "AKS and Cosmos DB must retain their distinct metric categories."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_role_assignment.aks_law_monitoring) == 1 && length(azurerm_kubernetes_cluster.main.oms_agent) == 1 && length(azurerm_monitor_diagnostic_setting.apim) == 1
    error_message = "Unexpected monitoring dependencies in default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_role_assignment.aks_law_monitoring) == 0 && length(azurerm_kubernetes_cluster.main.oms_agent) == 0 && length(azurerm_monitor_diagnostic_setting.apim) == 0
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}

run "storage_and_event_hub_parent_ids" {
  command = plan

  override_resource {
    target          = azurerm_storage_account.assets
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/gameassets" }
  }

  override_resource {
    target          = azurerm_eventhub_namespace.main
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.EventHub/namespaces/gameevents" }
  }

  assert {
    condition = alltrue([
      for container in [azurerm_storage_container.game_assets, azurerm_storage_container.player_saves, azurerm_storage_container.telemetry_archive] :
      container.storage_account_id == azurerm_storage_account.assets.id
    ])
    error_message = "All three containers must belong to the game asset storage account."
  }

  assert {
    condition = alltrue([
      for hub in [azurerm_eventhub.telemetry, azurerm_eventhub.matchmaking, azurerm_eventhub.audit] :
      hub.namespace_id == azurerm_eventhub_namespace.main.id
    ])
    error_message = "The telemetry, matchmaking and audit hubs must use the game events namespace."
  }
}
