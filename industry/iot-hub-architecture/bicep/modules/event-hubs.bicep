param namespaceName string
param location string

@allowed(['Basic', 'Standard', 'Premium'])
param sku string = 'Standard'

param capacity int = 1
param retentionDays int = 1
param logAnalyticsWorkspaceId string
param tags object = {}

resource namespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' = {
  name: namespaceName
  location: location
  sku: {
    name: sku
    tier: sku
    capacity: capacity
  }
  properties: {
    isAutoInflateEnabled: sku == 'Standard'
    maximumThroughputUnits: sku == 'Standard' ? 10 : 0
  }
  tags: tags
}

resource telemetryHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  parent: namespace
  name: 'evh-telemetry'
  properties: {
    partitionCount: 4
    messageRetentionInDays: retentionDays
  }
}

resource alertsHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  parent: namespace
  name: 'evh-alerts'
  properties: {
    partitionCount: 2
    messageRetentionInDays: retentionDays
  }
}

resource streamAnalyticsCG 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2022-10-01-preview' = {
  parent: telemetryHub
  name: 'cg-streamanalytics'
}

resource functionsCG 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2022-10-01-preview' = {
  parent: telemetryHub
  name: 'cg-functions'
}

resource iotHubSendRule 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2022-10-01-preview' = {
  parent: telemetryHub
  name: 'ar-iothub-send'
  properties: {
    rights: ['Send']
  }
}

resource streamAnalyticsListenRule 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2022-10-01-preview' = {
  parent: telemetryHub
  name: 'ar-streamanalytics-listen'
  properties: {
    rights: ['Listen']
  }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${namespaceName}'
  scope: namespace
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'ArchiveLogs'
        enabled: true
      }
      {
        category: 'OperationalLogs'
        enabled: true
      }
      {
        category: 'AutoScaleLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output namespaceName string = namespace.name
output telemetryHubName string = telemetryHub.name
output alertsHubName string = alertsHub.name
output functionsConsumerGroupName string = functionsCG.name

@secure()
output streamAnalyticsListenKey string = streamAnalyticsListenRule.listKeys().primaryKey

@secure()
output iotHubSendConnectionString string = iotHubSendRule.listKeys().primaryConnectionString

@secure()
output defaultConnectionString string = namespace.listKeys('RootManageSharedAccessKey').primaryConnectionString
