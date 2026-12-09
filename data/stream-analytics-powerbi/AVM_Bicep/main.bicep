@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Streaming units for ASA job')
param streamingUnits int = 3

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var storageName = 'st${projectName}${resourceSuffix}'
var evhnsName = 'evhns-${projectName}-${resourceSuffix}'
var asaJobName = 'asa-${projectName}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

resource outputContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageName}/default/asa-output'
  properties: {
    publicAccess: 'None'
  }
  dependsOn: [storageAccount]
}

// For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
module evhNamespaceAvm 'br/public:avm/res/event-hub/namespace:0.15.3' = {
  name: 'avm-${uniqueString(deployment().name, evhnsName, 'evhNamespace')}'
  params: {
    name: evhnsName
    location: location
    tags: commonTags
    skuCapacity: 1
    skuName: 'Standard'
    disableLocalAuth: false
    authorizationRules: []
    publicNetworkAccess: 'Enabled'
    kafkaEnabled: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource evhNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' existing = {
  name: evhnsName
}

resource inputHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: 'asa-input'
  parent: evhNamespace
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
  dependsOn: [
    evhNamespaceAvm
  ]
}

resource asaConsumerGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2022-10-01-preview' = {
  name: 'asa-consumer'
  parent: inputHub
}

resource asaJob 'Microsoft.StreamAnalytics/streamingjobs@2021-10-01-preview' = {
  name: asaJobName
  location: location
  tags: commonTags
  identity: { type: 'SystemAssigned' }
  properties: {
    sku: { name: 'Standard' }
    compatibilityLevel: '1.2'
    dataLocale: 'en-US'
    eventsLateArrivalMaxDelayInSeconds: 60
    eventsOutOfOrderMaxDelayInSeconds: 50
    eventsOutOfOrderPolicy: 'Adjust'
    outputErrorPolicy: 'Drop'
    transformation: {
      name: 'MainTransformation'
      properties: {
        streamingUnits: streamingUnits
        query: '''
SELECT
  System.Timestamp() AS WindowEnd,
  deviceId,
  COUNT(*) AS EventCount,
  AVG(CAST(temperature AS FLOAT)) AS AvgTemperature,
  MAX(CAST(temperature AS FLOAT)) AS MaxTemperature
INTO [BlobOutput]
FROM [EventHubInput] TIMESTAMP BY EventEnqueuedUtcTime
GROUP BY
  deviceId,
  TumblingWindow(second, 30)
'''
      }
    }
  }
}

resource asaDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-asa-${resourceSuffix}'
  scope: asaJob
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'Execution'
        enabled: true
      }
      {
        category: 'Authoring'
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

output streamAnalyticsJobName string = asaJob.name
output eventhubNamespaceName string = evhNamespace.name
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalytics.id
