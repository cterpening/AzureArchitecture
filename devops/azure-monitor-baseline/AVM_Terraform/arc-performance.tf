variable "arc_host" {
  description = "Existing Arc-enabled machine to collect guest performance counters from. Omit to leave Arc collection off."
  type = object({
    name                = string
    resource_group_name = string
  })
  default = null
  validation {
    condition     = var.arc_host == null ? true : alltrue([for value in values(var.arc_host) : try(trimspace(value) != "" && length(split("/", value)) == 1, false)])
    error_message = "Provide a machine name and resource group name, without resource ID path segments."
  }
}

data "azurerm_arc_machine" "performance" {
  count               = var.arc_host == null ? 0 : 1
  name                = var.arc_host.name
  resource_group_name = var.arc_host.resource_group_name

  lifecycle {
    precondition {
      condition     = var.enable_monitoring
      error_message = "Arc performance collection needs the starter's Log Analytics workspace. Set enable_monitoring to true."
    }
  }
}

locals {
  arc_profiles = {
    linux = {
      kind     = "Linux"
      counters = ["Processor(*)\\% Processor Time", "Memory(*)\\Available MBytes Memory"]
    }
    windows = {
      kind     = "Windows"
      counters = ["\\Processor Information(_Total)\\% Processor Time", "\\Memory\\Available MBytes"]
    }
  }
  arc_profile = var.arc_host == null ? null : local.arc_profiles[lower(data.azurerm_arc_machine.performance[0].os_type)]
}

resource "azurerm_arc_machine_extension" "performance" {
  count                     = var.arc_host == null ? 0 : 1
  name                      = "AzureMonitor${local.arc_profile.kind}Agent"
  arc_machine_id            = data.azurerm_arc_machine.performance[0].id
  location                  = data.azurerm_arc_machine.performance[0].location
  publisher                 = "Microsoft.Azure.Monitor"
  type                      = "AzureMonitor${local.arc_profile.kind}Agent"
  type_handler_version      = "1.0"
  automatic_upgrade_enabled = true
  tags                      = local.common_tags
}

resource "azurerm_monitor_data_collection_rule" "performance" {
  count               = var.arc_host == null ? 0 : 1
  name                = "dcr-${var.project_name}-${local.resource_suffix}-arc"
  resource_group_name = var.arc_host.resource_group_name
  location            = azurerm_resource_group.main.location
  kind                = local.arc_profile.kind
  tags                = local.common_tags

  data_sources {
    performance_counter {
      name                          = "guestCpuMemory"
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60
      counter_specifiers            = local.arc_profile.counters
    }
  }
  destinations {
    log_analytics {
      name                  = "baselineWorkspace"
      workspace_resource_id = one(azurerm_log_analytics_workspace.main[*].id)
    }
  }
  data_flow {
    streams      = ["Microsoft-Perf"]
    destinations = ["baselineWorkspace"]
  }
}

resource "azurerm_monitor_data_collection_rule_association" "performance" {
  count                   = var.arc_host == null ? 0 : 1
  name                    = "baseline-perf-${var.project_name}-${local.resource_suffix}"
  target_resource_id      = data.azurerm_arc_machine.performance[0].id
  data_collection_rule_id = azurerm_monitor_data_collection_rule.performance[0].id
}
