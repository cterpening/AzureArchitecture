###############################################################################
# Action Group for Service Health notifications
###############################################################################
module "actiongroup_main" {
  source  = "Azure/avm-res-insights-actiongroup/azurerm"
  version = "0.3.0"

  name             = local.action_group_name
  tags             = local.tags
  enable_telemetry = var.enable_avm_telemetry
  parent_id        = azurerm_resource_group.main.id
  location         = "global"
  short_name       = "svchealth"
  email_receivers  = { operations = { name = "ops-email", email_address = var.alert_email_address, use_common_alert_schema = true } }
}

###############################################################################
# Service Health Alert — Service Issues (outages)
###############################################################################
resource "azurerm_monitor_activity_log_alert" "service_issue" {
  name                = "alert-svchealth-issue-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  description         = "Alert on Azure service outages affecting monitored regions"
  tags                = local.tags

  criteria {
    category = "ServiceHealth"

    service_health {
      events    = ["Incident"]
      locations = var.monitored_regions
      services  = var.monitored_services
    }
  }

  action {
    action_group_id = module.actiongroup_main.resource_id
  }
}

###############################################################################
# Service Health Alert — Planned Maintenance
###############################################################################
resource "azurerm_monitor_activity_log_alert" "planned_maintenance" {
  name                = "alert-svchealth-maintenance-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  description         = "Alert on planned maintenance events"
  tags                = local.tags

  criteria {
    category = "ServiceHealth"

    service_health {
      events    = ["Maintenance"]
      locations = var.monitored_regions
      services  = var.monitored_services
    }
  }

  action {
    action_group_id = module.actiongroup_main.resource_id
  }
}

###############################################################################
# Service Health Alert — Health Advisories
###############################################################################
resource "azurerm_monitor_activity_log_alert" "health_advisory" {
  name                = "alert-svchealth-advisory-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  description         = "Alert on Azure service health advisories and security advisories"
  tags                = local.tags

  criteria {
    category = "ServiceHealth"

    service_health {
      events    = ["Informational", "ActionRequired"]
      locations = var.monitored_regions
      services  = var.monitored_services
    }
  }

  action {
    action_group_id = module.actiongroup_main.resource_id
  }
}

###############################################################################
# Data source — subscription ID
###############################################################################
data "azurerm_client_config" "current" {}
