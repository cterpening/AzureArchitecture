param namespaceName string
param hubName string
param storageName string
param publisherId string
param archiverId string
param cloudArchiver object
param name string
param location string
param tags object

resource ns 'Microsoft.EventHub/namespaces@2024-01-01' existing = { name: namespaceName }
resource hub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' existing = { parent: ns, name: hubName }
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }
resource service 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = { parent: storage, name: 'default' }
resource archive 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: service
  name: 'edge-measurements'
  properties: { publicAccess: 'None' }
}
var sender = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2b629674-e913-4c01-ae53-ef4638d8f975')
var receiver = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a638d3c7-ab3a-418d-83e6-5f17a39d4fde')
var writer = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
resource publish 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hub.id, publisherId, sender)
  scope: hub
  properties: { principalId: publisherId, principalType: 'ServicePrincipal', roleDefinitionId: sender }
}
resource read 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hub.id, archiverId, receiver)
  scope: hub
  properties: { principalId: archiverId, principalType: 'ServicePrincipal', roleDefinitionId: receiver }
}
resource persist 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(archive.id, archiverId, writer)
  scope: archive
  properties: { principalId: archiverId, principalType: 'ServicePrincipal', roleDefinitionId: writer }
}

resource collector 'Microsoft.App/containerApps@2024-03-01' = if (!empty(cloudArchiver)) {
  name: name
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${cloudArchiver.identityId}': {} }
  }
  properties: {
    managedEnvironmentId: cloudArchiver.environmentId
    configuration: {
      activeRevisionsMode: 'Single'
      registries: [{ server: cloudArchiver.registry, identity: cloudArchiver.identityId }]
    }
    template: {
      containers: [{
        name: 'archiver'
        image: cloudArchiver.image
        resources: { cpu: json('0.25'), memory: '0.5Gi' }
        env: [
          { name: 'EVENT_HUB_NAMESPACE', value: '${namespaceName}.servicebus.windows.net' }
          { name: 'ARCHIVE_BLOB_URL', value: storage.properties.primaryEndpoints.blob }
          { name: 'AZURE_CLIENT_ID', value: cloudArchiver.clientId }
        ]
      }]
      scale: { minReplicas: 1, maxReplicas: 1 }
    }
  }
  dependsOn: [read, persist]
}
