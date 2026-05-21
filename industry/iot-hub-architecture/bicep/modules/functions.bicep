param planName string
param appName string
param location string

@allowed(['Y1', 'EP1', 'EP2', 'EP3'])
param sku string = 'Y1'

param storageAccountName string

@secure()
param storageAccountKey string

@secure()
param eventHubConnectionString string

param telemetryEventHubName string
param functionsConsumerGroup string
param alertsEventHubName string

@secure()
param cosmosConnectionString string

param cosmosDatabase string
param cosmosEventsContainer string

@secure()
param iotHubConnectionString string

param keyVaultUri string
param appInsightsConnectionString string
param logAnalyticsWorkspaceId string
param tags object = {}

var storageConnectionString = 'DefaultEndpointsProtocol=https;AccountName=${storageAccountName};AccountKey=${storageAccountKey};EndpointSuffix=${environment().suffixes.storage}'

resource plan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: planName
  location: location
  kind: 'linux'
  sku: {
    name: sku
  }
  properties: {
    reserved: true
  }
  tags: tags
}

resource funcApp 'Microsoft.Web/sites@2022-09-01' = {
  name: appName
  location: location
  kind: 'functionapp,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: plan.id
    siteConfig: {
      linuxFxVersion: 'Python|3.11'
      appSettings: [
        {
          name: 'AzureWebJobsStorage'
          value: storageConnectionString
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'python'
        }
        {
          name: 'EventHubConnectionString'
          value: eventHubConnectionString
        }
        {
          name: 'TelemetryEventHubName'
          value: telemetryEventHubName
        }
        {
          name: 'TelemetryConsumerGroup'
          value: functionsConsumerGroup
        }
        {
          name: 'AlertsEventHubName'
          value: alertsEventHubName
        }
        {
          name: 'CosmosDbConnectionString'
          value: cosmosConnectionString
        }
        {
          name: 'CosmosDbDatabase'
          value: cosmosDatabase
        }
        {
          name: 'CosmosDbEventsContainer'
          value: cosmosEventsContainer
        }
        {
          name: 'IoTHubConnectionString'
          value: iotHubConnectionString
        }
        {
          name: 'KeyVaultUri'
          value: keyVaultUri
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsightsConnectionString
        }
      ]
    }
    httpsOnly: true
  }
  tags: tags
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${appName}'
  scope: funcApp
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'FunctionAppLogs'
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

output appName string = funcApp.name
output defaultHostname string = funcApp.properties.defaultHostName
output principalId string = funcApp.identity.principalId
