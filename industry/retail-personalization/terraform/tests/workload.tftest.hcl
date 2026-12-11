mock_provider "azurerm" {}
mock_provider "random" {}

variables {
  project_name    = "retail"
  resource_suffix = "abc123"
}

run "retail_workload" {
  command = plan

  assert {
    condition = (
      azurerm_cognitive_deployment.gpt4o.name == "gpt-4o" &&
      azurerm_cognitive_deployment.gpt4o.model[0].format == "OpenAI" &&
      azurerm_cognitive_deployment.gpt4o.model[0].name == "gpt-4o" &&
      azurerm_cognitive_deployment.gpt4o.model[0].version == "2024-11-20" &&
      azurerm_cognitive_deployment.gpt4o.sku[0].name == "Standard" &&
      azurerm_cognitive_deployment.gpt4o.sku[0].capacity == 1
    )
    error_message = "Preserve the model, regional Standard deployment and one unit of model capacity."
  }

  assert {
    condition = (
      azurerm_cosmosdb_sql_container.user_preferences.partition_key_paths == tolist(["/userId"]) &&
      azurerm_cosmosdb_sql_container.user_preferences.partition_key_kind == "Hash" &&
      azurerm_cosmosdb_sql_container.user_preferences.throughput == 400 &&
      length(azurerm_monitor_diagnostic_setting.cosmosdb) == 1
    )
    error_message = "User preferences must retain their hash partition and 400 RU/s with diagnostics enabled by default."
  }
}

run "monitoring_disabled" {
  command = plan

  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.cosmosdb) == 0
    error_message = "Disabling monitoring should omit both the diagnostic setting and its workspace."
  }
}
