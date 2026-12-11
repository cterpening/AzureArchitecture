@description('Project name (max 14 chars, lowercase alphanumeric).')
@maxLength(14)
param projectName string

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

@description('Log Analytics retention in days.')
param logRetentionDays int = 30

@description('Resource owner.')
param owner string

@description('Cost center.')
param costCenter string

@description('Additional tags.')
param tags object = {}

@description('Optional publisherId and archiverId service principal object IDs for OPC UA edge telemetry.')
param edgeTelemetry object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = take(uniqueString(resourceGroup().id, projectName), 6)
var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Internal'
  },
  tags
)

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'st${projectName}${resourceSuffix}'
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource iotDataContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/iot-data'
  properties: {
    publicAccess: 'None'
  }
}

resource iotHub 'Microsoft.Devices/IotHubs@2023-06-30' = {
  name: 'iot-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  sku: {
    name: 'S1'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    routing: {
      endpoints: {
        storageContainers: [
          {
            name: 'storage-endpoint'
            connectionString: storageAccount.listKeys().keys[0].value
            containerName: 'iot-data'
            batchFrequencyInSeconds: 60
            maxChunkSizeInBytes: 314572800
            encoding: 'JSON'
            authenticationType: 'keyBased'
          }
        ]
      }
      routes: [
        {
          name: 'storage-route'
          source: 'DeviceMessages'
          endpointNames: [
            'storage-endpoint'
          ]
          isEnabled: true
          condition: 'true'
        }
      ]
    }
  }
}

module digitalTwinsAvm 'br/public:avm/res/digital-twins/digital-twins-instance:0.5.0' = {
  name: 'avm-${uniqueString(deployment().name, 'dt-${projectName}-${resourceSuffix}', 'digitalTwins')}'
  params: {
    name: 'dt-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource digitalTwins 'Microsoft.DigitalTwins/digitalTwinsInstances@2023-01-31' existing = {
  name: 'dt-${projectName}-${resourceSuffix}'
}

resource eventHubNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' = {
  name: 'evhns-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Standard'
    capacity: 1
  }
  properties: {}
}

resource iotEventsHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  parent: eventHubNamespace
  name: 'iot-events'
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-iot'
  scope: iotHub
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'Connections'
        enabled: true
      }
      {
        category: 'DeviceTelemetry'
        enabled: true
      }
      {
        category: 'C2DCommands'
        enabled: true
      }
      {
        category: 'DeviceIdentityOperations'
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

module edgeTelemetryAccess '../bicep/edge-telemetry.bicep' = if (!empty(edgeTelemetry)) {
  name: 'edge-telemetry-access'
  params: {
    namespaceName: eventHubNamespace.name
    hubName: iotEventsHub.name
    storageName: storageAccount.name
    publisherId: edgeTelemetry.publisherId
    archiverId: edgeTelemetry.archiverId
    cloudArchiver: edgeTelemetry.?cloudArchiver ?? {}
    name: 'archive-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
  }
}

output resourceGroupName string = resourceGroup().name
output iotHubHostname string = iotHub.properties.hostName
output digitalTwinsEndpoint string = digitalTwins.properties.hostName
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
