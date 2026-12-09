# The Arc cluster and custom location already own the resource group. Release the
# old starter's ownership when upgrading without deleting the group's contents.
removed {
  from = azurerm_resource_group.main
  lifecycle {
    destroy = false
  }
}

data "azurerm_client_config" "current" {}

locals {
  custom_location_parts = split("/", var.custom_location_id)
  resource_group_name   = try(local.custom_location_parts[4], "")
  controller_name       = "arc-dc-${var.workload}-${var.environment}"
  workspace_name        = "log-${var.workload}-${var.environment}"

  # Preserve storage, service, security and sizing choices from the cluster profile.
  controller_spec = merge(var.controller_profile.spec, {
    docker = var.controller_image
    settings = merge(var.controller_profile.spec.settings, {
      azure = merge(var.controller_profile.spec.settings.azure, {
        subscription      = data.azurerm_client_config.current.subscription_id
        resourceGroup     = local.resource_group_name
        location          = var.location
        connectionMode    = "direct"
        autoUploadLogs    = tostring(var.enable_monitoring)
        autoUploadMetrics = tostring(var.enable_monitoring)
      })
      controller = merge(var.controller_profile.spec.settings.controller, {
        displayName = local.controller_name
      })
    })
  })
}

resource "azurerm_resource_group_template_deployment" "arc_data_controller" {
  name                = "arc-data-controller"
  resource_group_name = local.resource_group_name
  deployment_mode     = "Incremental"
  tags                = local.tags

  lifecycle {
    precondition {
      condition     = lower(try(local.custom_location_parts[2], "")) == lower(data.azurerm_client_config.current.subscription_id)
      error_message = "Use the Azure subscription that contains the Arc custom location."
    }
  }

  parameters_content = jsonencode({
    customLocationId  = { value = var.custom_location_id }
    profileApiVersion = { value = var.controller_profile.apiVersion }
    controllerSpec    = { value = local.controller_spec }
    workspaceName     = { value = local.workspace_name }
  })

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters = {
      customLocationId  = { type = "string" }
      profileApiVersion = { type = "string" }
      controllerSpec    = { type = "object" }
      workspaceName     = { type = "string" }
    }
    resources = [{
      type       = "Microsoft.AzureArcData/dataControllers"
      apiVersion = "2026-01-01"
      name       = local.controller_name
      location   = var.location
      tags       = local.tags
      extendedLocation = {
        name = "[parameters('customLocationId')]"
        type = "CustomLocation"
      }
      properties = merge({
        infrastructure = "[parameters('controllerSpec').infrastructure]"
        k8sRaw = {
          apiVersion = "[parameters('profileApiVersion')]"
          kind       = "DataController"
          metadata = {
            name      = "datacontroller"
            namespace = "[reference(parameters('customLocationId'), '2021-08-15').namespace]"
          }
          spec = "[parameters('controllerSpec')]"
        }
        }, var.enable_monitoring ? {
        logAnalyticsWorkspaceConfig = {
          workspaceId = "[reference(resourceId('Microsoft.OperationalInsights/workspaces', parameters('workspaceName')), '2022-10-01').customerId]"
          primaryKey  = "[listKeys(resourceId('Microsoft.OperationalInsights/workspaces', parameters('workspaceName')), '2022-10-01').primarySharedKey]"
        }
      } : {})
    }]
  })
  depends_on = [azurerm_log_analytics_workspace.main]
}
