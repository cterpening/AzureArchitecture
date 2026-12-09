mock_provider "azurerm" {
  mock_resource "azurerm_eventhub_namespace" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/mock/providers/Microsoft.EventHub/namespaces/mockevents" }
  }
  mock_resource "azurerm_storage_account" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/mock/providers/Microsoft.Storage/storageAccounts/mockstore" }
  }
}

mock_provider "random" {}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      azurerm_eventhub.main.namespace_id == azurerm_eventhub_namespace.main.id &&
      azurerm_eventhub.main.partition_count == var.eventhub_partition_count &&
      azurerm_eventhub_authorization_rule.function_listen.listen &&
      !azurerm_eventhub_authorization_rule.function_listen.send &&
      !azurerm_eventhub_authorization_rule.function_listen.manage &&
      azurerm_storage_container.checkpoints.storage_account_id == azurerm_storage_account.function.id &&
      azurerm_storage_account.function.allow_nested_items_to_be_public &&
      azurerm_storage_container.checkpoints.container_access_type == "private" &&
      one(azurerm_monitor_diagnostic_setting.eventhub.enabled_metric).category == "AllMetrics"
    )
    error_message = "The worker needs listen-only access, private checkpoints on its storage account and namespace metrics."
  }

  assert {
    condition = (
      azurerm_linux_function_app.main.site_config[0].application_stack[0].dotnet_version == "10.0" &&
      azurerm_linux_function_app.main.site_config[0].application_stack[0].use_dotnet_isolated_runtime &&
      azurerm_linux_function_app.main.app_settings["FUNCTIONS_WORKER_RUNTIME"] == "dotnet-isolated" && length(azurerm_linux_function_app.main.identity) == (var.enable_managed_identity ? 1 : 0)
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables {
    enable_application_insights = false
    enable_managed_identity     = false
    function_app_runtime        = "dotnet"
  }

  assert {
    condition = (
      azurerm_linux_function_app.main.site_config[0].application_stack[0].dotnet_version == "10.0" &&
      azurerm_linux_function_app.main.site_config[0].application_stack[0].use_dotnet_isolated_runtime &&
      azurerm_linux_function_app.main.app_settings["FUNCTIONS_WORKER_RUNTIME"] == "dotnet-isolated" && length(azurerm_linux_function_app.main.identity) == (var.enable_managed_identity ? 1 : 0)
    )
    error_message = "The hosted runtime or its required settings changed."
  }

  assert {
    condition     = azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}

run "node_on_dedicated" {
  command = plan
  variables {
    function_app_plan_type       = "Dedicated"
    function_app_sku             = "P1v3"
    function_app_runtime         = "node"
    function_app_runtime_version = "24"
  }
  assert {
    condition = (azurerm_service_plan.main.sku_name == "P1v3" &&
      azurerm_linux_function_app.main.site_config[0].application_stack[0].node_version == "24" &&
    azurerm_linux_function_app.main.app_settings["FUNCTIONS_WORKER_RUNTIME"] == "node")
    error_message = "The Dedicated plan must still accept a non-.NET worker."
  }
}

run "legacy_linux_consumption" {
  command = plan
  variables {
    function_app_plan_type = "Consumption"
  }
  expect_failures = [var.function_app_plan_type]
}
