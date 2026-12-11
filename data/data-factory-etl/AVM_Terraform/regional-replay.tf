variable "regional_replay" {
  description = "Second-region factory and read-write Azure SQL failover-group listener for finance replay."
  type = object({
    recoveryFactoryName   = string
    recoveryLocation      = string
    recoveryResourceGroup = string
    sqlListener           = string
    database              = string
    primaryRuntime        = string
    recoveryRuntime       = string
  })
  default = null
  validation {
    condition     = var.regional_replay == null ? true : alltrue([for input in values(var.regional_replay) : try(length(trimspace(input)) > 0, false)])
    error_message = "Supply a separate recovery factory, region and resource group, a read-write listener and both runtime names."
  }
}

module "factory_recovery" {
  count               = var.regional_replay == null ? 0 : 1
  source              = "Azure/avm-res-datafactory-factory/azurerm"
  version             = "0.3.0"
  managed_identities  = { system_assigned = true }
  enable_telemetry    = var.enable_avm_telemetry
  name                = var.regional_replay.recoveryFactoryName
  location            = var.regional_replay.recoveryLocation
  resource_group_name = var.regional_replay.recoveryResourceGroup
  tags                = local.common_tags
}

locals {
  replay_factories = var.regional_replay == null ? {} : {
    primary = {
      name    = module.factory_main.name
      group   = azurerm_resource_group.main.name
      runtime = var.regional_replay.primaryRuntime
    }
    recovery = {
      name    = module.factory_recovery[0].name
      group   = var.regional_replay.recoveryResourceGroup
      runtime = var.regional_replay.recoveryRuntime
    }
  }
}

resource "azurerm_resource_group_template_deployment" "regional_replay" {
  for_each            = local.replay_factories
  name                = "finance-${each.key}-pipeline"
  deployment_mode     = "Incremental"
  resource_group_name = each.value.group
  template_content    = file("${path.module}/../replay/factory.json")
  parameters_content = jsonencode({
    factoryName        = { value = each.value.name }
    sqlListener        = { value = var.regional_replay.sqlListener }
    database           = { value = var.regional_replay.database }
    integrationRuntime = { value = each.value.runtime }
  })
  lifecycle {
    precondition {
      condition     = lower(var.regional_replay.recoveryLocation) != lower(var.location) && lower(var.regional_replay.recoveryFactoryName) != lower(module.factory_main.name)
      error_message = "Regional replay requires distinct factory names and Azure regions."
    }
  }
}
