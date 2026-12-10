mock_provider "azurerm" {
  mock_data "azurerm_arc_machine" {
    override_during = plan
    defaults = {
      id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-host/providers/Microsoft.HybridCompute/machines/branch-01"
      os_type  = "Linux"
      location = "westus2"
    }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-monitor/providers/Microsoft.OperationalInsights/workspaces/test-monitor" }
  }
  mock_resource "azurerm_monitor_data_collection_rule" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-host/providers/Microsoft.Insights/dataCollectionRules/dcr-arc" }
  }
  mock_data "azurerm_client_config" { defaults = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" } }
  mock_data "azurerm_subscription" { defaults = { id = "/subscriptions/00000000-0000-0000-0000-000000000001" } }
}
mock_provider "time" {}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "testab" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}

variables {
  project_name = "avmtest"
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      length(module.actiongroup_main) == 1 &&
      module.actiongroup_main[0].name == "ag-${var.project_name}-${local.resource_suffix}" &&
      length(azurerm_log_analytics_workspace.main) == 1 &&
      length(data.azurerm_arc_machine.performance) == 0 &&
      length(azurerm_arc_machine_extension.performance) == 0 &&
      length(azurerm_monitor_data_collection_rule.performance) == 0 &&
      length(azurerm_monitor_data_collection_rule_association.performance) == 0
    )
    error_message = "The workload must preserve its configuration and honor the monitoring toggle."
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
      length(module.actiongroup_main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_scheduled_query_rules_alert_v2.errors) == 0
    )
    error_message = "The workload must preserve its configuration and honor the monitoring toggle."
  }
}

run "linux_arc_collection" {
  command = plan
  variables {
    arc_host = { name = "branch-01", resource_group_name = "rg-host" }
  }
  assert {
    condition = (
      length(module.actiongroup_main) == 1 &&
      azurerm_arc_machine_extension.performance[0].type == "AzureMonitorLinuxAgent" &&
      azurerm_arc_machine_extension.performance[0].location == "westus2" &&
      azurerm_arc_machine_extension.performance[0].arc_machine_id == data.azurerm_arc_machine.performance[0].id &&
      azurerm_monitor_data_collection_rule_association.performance[0].target_resource_id == data.azurerm_arc_machine.performance[0].id &&
      azurerm_monitor_data_collection_rule_association.performance[0].data_collection_rule_id == azurerm_monitor_data_collection_rule.performance[0].id &&
      azurerm_monitor_data_collection_rule.performance[0].kind == "Linux" &&
      azurerm_monitor_data_collection_rule.performance[0].location == var.location &&
      one(azurerm_monitor_data_collection_rule.performance[0].destinations[0].log_analytics).workspace_resource_id == azurerm_log_analytics_workspace.main[0].id &&
      one(azurerm_monitor_data_collection_rule.performance[0].data_flow).streams == tolist(["Microsoft-Perf"]) &&
      one(azurerm_monitor_data_collection_rule.performance[0].data_flow).destinations == tolist(["baselineWorkspace"]) &&
      one(azurerm_monitor_data_collection_rule.performance[0].data_sources[0].performance_counter).sampling_frequency_in_seconds == 60 &&
      contains(one(azurerm_monitor_data_collection_rule.performance[0].data_sources[0].performance_counter).counter_specifiers, "Memory(*)\\Available MBytes Memory")
    )
    error_message = "The Linux agent must collect host counters into the selected workspace alongside the AVM action group."
  }
}

run "windows_arc_collection" {
  command = plan
  variables {
    arc_host = { name = "branch-01", resource_group_name = "rg-host" }
  }
  override_data {
    target          = data.azurerm_arc_machine.performance[0]
    override_during = plan
    values = {
      id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-host/providers/Microsoft.HybridCompute/machines/branch-01"
      os_type  = "windows"
      location = "westus2"
    }
  }
  assert {
    condition = (
      azurerm_arc_machine_extension.performance[0].type == "AzureMonitorWindowsAgent" &&
      azurerm_monitor_data_collection_rule.performance[0].kind == "Windows" &&
      contains(one(azurerm_monitor_data_collection_rule.performance[0].data_sources[0].performance_counter).counter_specifiers, "\\Memory\\Available MBytes")
    )
    error_message = "The Windows host must use the matching agent and counters."
  }
}

run "reject_arc_host_without_workspace" {
  command = plan
  variables {
    enable_monitoring = false
    arc_host          = { name = "branch-01", resource_group_name = "rg-host" }
  }
  expect_failures = [data.azurerm_arc_machine.performance[0]]
}
