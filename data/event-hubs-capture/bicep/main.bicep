// Azure Event Hubs Capture to ADLS Gen2
// Pattern #144 — data/event-hubs-capture

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'ehcapture'

@description('Owner tag.')
param owner string = 'data-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

var namespaceName = 'evhns-${workload}-${environment}'
var eventhubName = 'evh-${workload}-${environment}'
var adlsName = toLower(take(replace('dls${workload}${environment}', '-', ''), 24))
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource adls 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: adlsName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

resource ehNamespace 'Microsoft.EventHub/namespaces@2022-01-01-preview' = {
  name: namespaceName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
    capacity: 2
  }
  identity: {
    type: 'SystemAssigned'
  }
}

resource eventhub 'Microsoft.EventHub/namespaces/eventhubs@2022-01-01-preview' = {
  parent: ehNamespace
  name: eventhubName
  properties: {
    partitionCount: 4
    messageRetentionInDays: 7
    captureDescription: {
      enabled: true
      encoding: 'Avro'
      intervalInSeconds: 300
      sizeLimitInBytes: 314572800
      destination: {
        name: 'EventHubArchive.AzureBlockBlob'
        properties: {
          storageAccountResourceId: adls.id
          blobContainer: 'capture'
          archiveNameFormat: '{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}'
        }
      }
    }
  }
}

output eventhubNamespaceName string = ehNamespace.name
output adlsDfsEndpoint string = adls.properties.primaryEndpoints.dfs
