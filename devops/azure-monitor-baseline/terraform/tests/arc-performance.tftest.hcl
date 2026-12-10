mock_provider "azurerm" {
  override_during = plan
  mock_data "azurerm_arc_machine" {
    defaults = {
      id       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-machines/providers/Microsoft.HybridCompute/machines/branch-01"
      location = "westus2"
      os_type  = "linux"
    }
  }
  mock_resource "azurerm_resource_group" {
    defaults = { id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-monitor" }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    defaults = { id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-monitor/providers/Microsoft.OperationalInsights/workspaces/law-monitor" }
  }
  mock_resource "azurerm_monitor_action_group" {
    defaults = { id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-monitor/providers/Microsoft.Insights/actionGroups/ops" }
  }
  mock_resource "azurerm_monitor_data_collection_rule" {
    defaults = { id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-machines/providers/Microsoft.Insights/dataCollectionRules/guest-perf" }
  }
}

mock_provider "random" {
  override_during = plan
  mock_resource "random_string" {
    defaults = { result = "abc123" }
  }
}

variables {
  project_name = "monitor"
}

run "default_leaves_hosts_untouched" {
  command = plan
  assert {
    condition = (
      length(data.azurerm_arc_machine.performance) == 0 &&
      length(azurerm_arc_machine_extension.performance) == 0 &&
      length(azurerm_monitor_data_collection_rule.performance) == 0 &&
      length(azurerm_monitor_data_collection_rule_association.performance) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "Arc resources and host lookups require an explicit machine."
  }
}

run "linux_host_collection" {
  command = plan
  variables {
    arc_host = { name = "branch-01", resource_group_name = "rg-machines" }
  }
  assert {
    condition = (
      azurerm_arc_machine_extension.performance[0].arc_machine_id == data.azurerm_arc_machine.performance[0].id &&
      azurerm_arc_machine_extension.performance[0].type == "AzureMonitorLinuxAgent" &&
      azurerm_arc_machine_extension.performance[0].location == "westus2" &&
      azurerm_monitor_data_collection_rule_association.performance[0].target_resource_id == data.azurerm_arc_machine.performance[0].id &&
      azurerm_monitor_data_collection_rule_association.performance[0].data_collection_rule_id == azurerm_monitor_data_collection_rule.performance[0].id &&
      azurerm_monitor_data_collection_rule.performance[0].kind == "Linux" &&
      azurerm_monitor_data_collection_rule.performance[0].location == var.location &&
      one(azurerm_monitor_data_collection_rule.performance[0].destinations[0].log_analytics).workspace_resource_id == azurerm_log_analytics_workspace.main[0].id &&
      one(azurerm_monitor_data_collection_rule.performance[0].data_flow).destinations == tolist(["baselineWorkspace"]) &&
      one(azurerm_monitor_data_collection_rule.performance[0].data_flow).streams == tolist(["Microsoft-Perf"]) &&
      one(azurerm_monitor_data_collection_rule.performance[0].data_sources[0].performance_counter).sampling_frequency_in_seconds == 60 &&
      contains(one(azurerm_monitor_data_collection_rule.performance[0].data_sources[0].performance_counter).counter_specifiers, "Memory(*)\\Available MBytes Memory")
    )
    error_message = "The Linux agent and association must target the same machine, route guest counters to the baseline workspace and use the correct regions."
  }
}

run "windows_host_collection" {
  command = plan
  variables {
    arc_host = { name = "branch-01", resource_group_name = "rg-machines" }
  }
  override_data {
    target          = data.azurerm_arc_machine.performance[0]
    override_during = plan
    values = {
      id       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-machines/providers/Microsoft.HybridCompute/machines/branch-01"
      location = "westus2"
      os_type  = "Windows"
    }
  }
  assert {
    condition = (
      azurerm_arc_machine_extension.performance[0].type == "AzureMonitorWindowsAgent" &&
      azurerm_monitor_data_collection_rule.performance[0].kind == "Windows" &&
      contains(one(azurerm_monitor_data_collection_rule.performance[0].data_sources[0].performance_counter).counter_specifiers, "\\Memory\\Available MBytes")
    )
    error_message = "A Windows host needs the Windows agent and Windows counter paths."
  }
}

run "monitoring_off" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition     = length(azurerm_monitor_scheduled_query_rules_alert_v2.errors) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring must remove both the alert and its workspace."
  }
}

run "reject_arc_host_without_workspace" {
  command = plan
  variables {
    enable_monitoring = false
    arc_host          = { name = "branch-01", resource_group_name = "rg-machines" }
  }
  expect_failures = [data.azurerm_arc_machine.performance[0]]
}
