# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group_template_deployment" "eventgrid_namespace" {
  name                = "deploy-eventgrid-namespace"
  resource_group_name = azurerm_resource_group.rg.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.EventGrid/namespaces"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}"
        location   = local.location
        identity = {
          type = "SystemAssigned"
        }
        tags = local.tags
        properties = {
          topicSpacesConfiguration = {
            state                                      = "Enabled"
            maximumSessionExpiryInHours                = 24
            maximumClientSessionsPerAuthenticationName = 5
            routeTopicResourceId                       = "[concat(resourceGroup().id, '/providers/Microsoft.EventGrid/namespaces/evgns-${local.prefix}/topics/topic-${local.prefix}-telemetry')]"
          }
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/clientGroups"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/cg-devices"
        dependsOn  = ["[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"]
        properties = {
          description = "IoT device client group"
          query       = "attributes.type IN ['sensor', 'gateway', 'actuator']"
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/topicSpaces"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/ts-device-publish"
        dependsOn  = ["[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"]
        properties = {
          description    = "Device telemetry publishing topic space"
          topicTemplates = ["devices/$${client.authenticationName}/telemetry/#"]
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/topicSpaces"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/ts-device-subscribe"
        dependsOn  = ["[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"]
        properties = {
          description    = "Device command subscription topic space"
          topicTemplates = ["devices/$${client.authenticationName}/commands/#"]
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/permissionBindings"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/pb-devices-publish"
        dependsOn = [
          "[resourceId('Microsoft.EventGrid/namespaces/clientGroups', 'evgns-${local.prefix}', 'cg-devices')]",
          "[resourceId('Microsoft.EventGrid/namespaces/topicSpaces', 'evgns-${local.prefix}', 'ts-device-publish')]"
        ]
        properties = {
          clientGroupName = "cg-devices"
          topicSpaceName  = "ts-device-publish"
          permission      = "Publisher"
        }
      },
      {
        type       = "Microsoft.EventGrid/namespaces/permissionBindings"
        apiVersion = "2023-12-15-preview"
        name       = "evgns-${local.prefix}/pb-devices-subscribe"
        dependsOn = [
          "[resourceId('Microsoft.EventGrid/namespaces/clientGroups', 'evgns-${local.prefix}', 'cg-devices')]",
          "[resourceId('Microsoft.EventGrid/namespaces/topicSpaces', 'evgns-${local.prefix}', 'ts-device-subscribe')]"
        ]
        properties = {
          clientGroupName = "cg-devices"
          topicSpaceName  = "ts-device-subscribe"
          permission      = "Subscriber"
        }
      }
    ]
    outputs = {
      namespaceId = {
        type  = "string"
        value = "[resourceId('Microsoft.EventGrid/namespaces', 'evgns-${local.prefix}')]"
      }
    }
  })
}

module "namespace_ehn" {
  source  = "Azure/avm-res-eventhub-namespace/azurerm"
  version = "0.2.0"

  name                          = "evhns-${local.prefix}"
  location                      = local.location
  tags                          = local.tags
  resource_group_name           = azurerm_resource_group.rg.name
  public_network_access_enabled = true
  local_authentication_enabled  = true
  sku                           = "Standard"
  capacity                      = 1
  enable_telemetry              = false
}

resource "azurerm_eventhub" "telemetry" {
  name                = "evh-telemetry"
  namespace_name      = nonsensitive(module.namespace_ehn.resource.name)
  resource_group_name = azurerm_resource_group.rg.name
  partition_count     = 4
  message_retention   = 1
}
