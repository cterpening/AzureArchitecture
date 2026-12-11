@export()
@sealed()
type CaptureSettings = {
  namespace: string
  jobPrincipalId: string
  producerPrincipalId: string
  publicIngress: bool?
}

param settings CaptureSettings
param storageName string
param location string
param tags object

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = { parent: storage, name: 'default' }
var names = ['cdc-capture', 'cdc-validated']
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = [for n in names: {
  parent: blobs
  name: n
  properties: { publicAccess: 'None' }
}]
resource source 'Microsoft.EventHub/namespaces@2024-01-01' = {
  name: settings.namespace
  location: location
  sku: { name: 'Standard', tier: 'Standard', capacity: 1 }
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    disableLocalAuth: true
    publicNetworkAccess: (settings.?publicIngress ?? false) ? 'Enabled' : 'Disabled'
    minimumTlsVersion: '1.2'
  }
}
var reader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
var contributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
var sender = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2b629674-e913-4c01-ae53-ef4638d8f975')

resource captureWriter 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: containers[0]
  name: guid(containers[0].id, source.id, contributor)
  properties: { principalId: source.identity.principalId, principalType: 'ServicePrincipal', roleDefinitionId: contributor }
}
resource jobRoles 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (n, i) in names: {
  scope: containers[i]
  name: guid(containers[i].id, settings.jobPrincipalId, i == 0 ? reader : contributor)
  properties: { principalId: settings.jobPrincipalId, principalType: 'ServicePrincipal', roleDefinitionId: i == 0 ? reader : contributor }
}]
resource hub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: source
  name: 'inventory'
  properties: {
    partitionCount: 2
    retentionDescription: { cleanupPolicy: 'Delete', retentionTimeInHours: 24 }
    captureDescription: {
      enabled: true
      encoding: 'Avro'
      intervalInSeconds: 60
      sizeLimitInBytes: 10485760
      skipEmptyArchives: true
      destination: {
        name: 'EventHubArchive.AzureBlockBlob'
        identity: { type: 'SystemAssigned' }
        properties: {
          storageAccountResourceId: storage.id
          blobContainer: containers[0].name
          archiveNameFormat: '{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}'
        }
      }
    }
  }
  dependsOn: [captureWriter]
}
resource senderRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: hub
  name: guid(hub.id, settings.producerPrincipalId, sender)
  properties: { principalId: settings.producerPrincipalId, principalType: 'ServicePrincipal', roleDefinitionId: sender }
}
