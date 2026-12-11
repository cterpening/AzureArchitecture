@description('Azure region for all resources')
param location string = resourceGroup().location

type retailSourceSettings = {
  namespaceName: string
  producerId: string
}
@description('Dedicated Service Bus namespace and sender identity for optional Fabric retail inventory.')
param retailServiceBus retailSourceSettings?
param environment string = 'dev'
param workload string = 'fabric-rta'
param owner string = 'platform-team'
param costCenter string = 'CC-001'

param capacityAdministrators array = []

type mediaSettings = {
  workspaceIdentityId: string
  producerIdentityId: string
}
param mediaQoE mediaSettings?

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
var fabricName = toLower(replace('fabric${workload}${environment}', '-', ''))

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

resource eventhubNs 'Microsoft.EventHub/namespaces@2024-01-01' = {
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

resource eventhub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: eventhubNs
  name: 'evh-realtime'
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
}

resource mediaGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2024-01-01' = if (mediaQoE != null) {
  parent: eventhub
  name: 'media-qoe'
  properties: {}
}

var receiverId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a638d3c7-ab3a-418d-83e6-5f17a39d4fde')
var senderId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2b629674-e913-4c01-ae53-ef4638d8f975')

resource receiver 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (mediaQoE != null) {
  scope: eventhub
  name: guid(eventhub.id, mediaQoE!.workspaceIdentityId, receiverId)
  properties: {
    roleDefinitionId: receiverId
    principalId: mediaQoE!.workspaceIdentityId
    principalType: 'ServicePrincipal'
  }
}

resource sender 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (mediaQoE != null) {
  scope: eventhub
  name: guid(eventhub.id, mediaQoE!.producerIdentityId, senderId)
  properties: {
    roleDefinitionId: senderId
    principalId: mediaQoE!.producerIdentityId
    principalType: 'ServicePrincipal'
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
      members: capacityAdministrators
    }
  }
}

module retailBus 'retail-service-bus.bicep' = if (retailServiceBus != null) {
  name: 'retail-service-bus'
  params: {
    namespaceName: retailServiceBus!.namespaceName
    producerId: retailServiceBus!.producerId
    location: location
    tags: tags
  }
}

output storageAccountId string = storage.id
output eventhubNamespaceId string = eventhubNs.id
output fabricCapacityId string = fabricCapacity.id
