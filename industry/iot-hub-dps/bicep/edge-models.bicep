param settings object
param location string
param tags object

resource account 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: settings.accountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowSharedKeyAccess: false
    allowBlobPublicAccess: false
  }
}
resource service 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: account
  name: 'default'
}
resource models 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: service
  name: 'edge-models'
  properties: { publicAccess: 'None' }
}
var roles = [
  { id: '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1', principal: settings.readerId }
  { id: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe', principal: settings.publisherId }
]
resource grants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for grant in roles: {
  name: guid(models.id, grant.principal, grant.id)
  scope: models
  properties: {
    principalId: grant.principal
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', grant.id)
  }
}]
