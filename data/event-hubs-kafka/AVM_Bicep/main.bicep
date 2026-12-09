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

@description('Number of throughput units')
param throughputUnits int = 1

@description('Enable auto-inflate')
param autoInflateEnabled bool = false

@description('Max throughput units when auto-inflate enabled')
param maxThroughputUnits int = 10

@description('Partition count per hub')
param partitionCount int = 4

@description('Message retention in days')
param messageRetentionDays int = 1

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

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource captureStorage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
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

resource captureContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageName}/default/evhcapture'
  properties: {
    publicAccess: 'None'
  }
  dependsOn: [captureStorage]
}

// For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
module evhNamespaceAvm 'br/public:avm/res/event-hub/namespace:0.15.3' = {
  name: 'avm-${uniqueString(deployment().name, evhnsName, 'evhNamespace')}'
  params: {
    name: evhnsName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    skuCapacity: throughputUnits
    skuName: 'Standard'
    disableLocalAuth: false
    authorizationRules: []
    publicNetworkAccess: 'Enabled'
    kafkaEnabled: true
    isAutoInflateEnabled: autoInflateEnabled
    maximumThroughputUnits: autoInflateEnabled ? maxThroughputUnits : 0
    enableTelemetry: enableAvmTelemetry
  }
}

resource evhNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' existing = {
  name: evhnsName
}

resource telemetryHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: 'telemetry'
  parent: evhNamespace
  properties: {
    partitionCount: partitionCount
    messageRetentionInDays: messageRetentionDays
    captureDescription: {
      enabled: true
      encoding: 'Avro'
      intervalInSeconds: 300
      sizeLimitInBytes: 314572800
      destination: {
        name: 'EventHubArchive.AzureBlockBlob'
        properties: {
          archiveNameFormat: '{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}'
          blobContainer: 'evhcapture'
          storageAccountResourceId: captureStorage.id
        }
      }
    }
  }
  dependsOn: [
    evhNamespaceAvm
  ]
}

resource ordersHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: 'orders'
  parent: evhNamespace
  properties: {
    partitionCount: partitionCount
    messageRetentionInDays: messageRetentionDays
  }
  dependsOn: [
    evhNamespaceAvm
  ]
}

resource analyticsConsumerGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2022-10-01-preview' = {
  name: 'analytics-consumer'
  parent: telemetryHub
}

resource streamingConsumerGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2022-10-01-preview' = {
  name: 'streaming-consumer'
  parent: ordersHub
}

resource schemaGroup 'Microsoft.EventHub/namespaces/schemagroups@2022-10-01-preview' = {
  name: 'telemetry-schemas'
  parent: evhNamespace
  properties: {
    schemaCompatibility: 'Forward'
    schemaType: 'Avro'
  }
  dependsOn: [
    evhNamespaceAvm
  ]
}

resource evhnsDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-evhns-${resourceSuffix}'
  scope: evhNamespace
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ArchiveLogs'
        enabled: true
      }
      {
        category: 'OperationalLogs'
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
  dependsOn: [
    evhNamespaceAvm
  ]
}

output eventhubNamespaceName string = evhNamespace.name
output kafkaBootstrapServer string = '${evhNamespace.name}.servicebus.windows.net:9093'
output telemetryHubName string = telemetryHub.name
output ordersHubName string = ordersHub.name
output captureStorageAccount string = captureStorage.name
output logAnalyticsWorkspaceId string = logAnalytics.id
