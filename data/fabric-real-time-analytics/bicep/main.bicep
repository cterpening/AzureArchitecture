@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'fabric-rta'
param owner string = 'platform-team'
param costCenter string = 'CC-001'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}
var storageName = 'stfabric${environment}'
var evhnsName = 'evhns-${workload}-${environment}'
var lawName = 'law-${workload}-${environment}'
var fabricName = 'fabric-${workload}-${environment}'

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    isHnsEnabled: true
    supportsHttpsTrafficOnly: true
  }
}

resource eventhubNs 'Microsoft.EventHub/namespaces@2022-10-01-preview' = {
  name: evhnsName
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

resource eventhub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  parent: eventhubNs
  name: 'evh-realtime'
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
}

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource diagEvhns 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-evhns'
  scope: eventhubNs
  properties: {
    workspaceId: law.id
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
}

resource fabricCapacity 'Microsoft.Fabric/capacities@2023-11-01' = {
  name: fabricName
  location: location
  tags: tags
  sku: {
    name: 'F2'
    tier: 'Fabric'
  }
  properties: {
    administration: {
      members: []
    }
  }
}

output storageAccountId string = storage.id
output eventhubNamespaceId string = eventhubNs.id
output fabricCapacityId string = fabricCapacity.id
