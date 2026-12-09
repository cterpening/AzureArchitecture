param location string
param name string
param tags object
param storageName string
param principalId string

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = {
  parent: storage
  name: 'default'
}
resource incoming 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobs
  name: 'incoming-documents'
  properties: { publicAccess: 'None' }
}

resource bus 'Microsoft.ServiceBus/namespaces@2024-01-01' = {
  name: name
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: { disableLocalAuth: true, minimumTlsVersion: '1.2' }
}
resource commands 'Microsoft.ServiceBus/namespaces/queues@2024-01-01' = {
  parent: bus
  name: 'classify'
  properties: { maxDeliveryCount: 5, deadLetteringOnMessageExpiration: true }
}
resource classifier 'Microsoft.CognitiveServices/accounts@2024-10-01' = {
  name: name
  location: location
  tags: tags
  kind: 'FormRecognizer'
  sku: { name: 'S0' }
  properties: { customSubDomainName: name, disableLocalAuth: true }
}
resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-05-15' = {
  name: name
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    disableLocalAuth: true
    capabilities: [{ name: 'EnableServerless' }]
    consistencyPolicy: { defaultConsistencyLevel: 'Session' }
    locations: [{ locationName: location, failoverPriority: 0 }]
  }
}
resource database 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-05-15' = {
  parent: cosmos
  name: 'documents'
  properties: { resource: { id: 'documents' } }
}
resource manifests 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-05-15' = {
  parent: database
  name: 'manifests'
  properties: { resource: { id: 'manifests', partitionKey: { paths: ['/id'], kind: 'Hash' } } }
}

var readerRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
var receiverRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0')
var classifyRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a97b65f3-24c7-4388-baec-2e87135dc908')
resource readDocuments 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(incoming.id, principalId, readerRole)
  scope: incoming
  properties: { principalId: principalId, principalType: 'ServicePrincipal', roleDefinitionId: readerRole }
}
resource receiveCommands 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(commands.id, principalId, receiverRole)
  scope: commands
  properties: { principalId: principalId, principalType: 'ServicePrincipal', roleDefinitionId: receiverRole }
}
resource classifyDocuments 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(classifier.id, principalId, classifyRole)
  scope: classifier
  properties: { principalId: principalId, principalType: 'ServicePrincipal', roleDefinitionId: classifyRole }
}
resource writeManifest 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-05-15' = {
  parent: cosmos
  name: guid(manifests.id, principalId, 'manifest-writer')
  properties: {
    principalId: principalId
    roleDefinitionId: resourceId('Microsoft.DocumentDB/databaseAccounts/sqlRoleDefinitions', cosmos.name, '00000000-0000-0000-0000-000000000002')
    scope: '${cosmos.id}/dbs/${database.name}/colls/${manifests.name}'
  }
}
