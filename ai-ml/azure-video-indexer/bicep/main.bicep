@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'media-team@example.com'
@description('Cost center')
param costCenter string = 'CC-MEDIA-001'
@description('ARM ID of an existing Standard StorageV2 account for media. Leave empty to create one.')
param existingStorageAccountId string = ''
@description('Set to false when this identity already has the Blob Data Contributor grant on the selected storage account.')
param assignStorageRole bool = true

var tags = {
  Environment: environment
  Workload: 'videoindexer'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

var createStorage = empty(existingStorageAccountId)
var storageIdParts = split(existingStorageAccountId, '/')
var storageAccountName = createStorage ? 'stvi${uniqueString(resourceGroup().id)}' : last(storageIdParts)

resource media 'Microsoft.Storage/storageAccounts@2023-05-01' = if (createStorage) {
  name: storageAccountName
  location: location
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  tags: tags
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

resource videoIndexer 'Microsoft.VideoIndexer/accounts@2024-01-01' = {
  name: 'vi-${environment}'
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    storageServices: {
      resourceId: createStorage ? media.id : existingStorageAccountId
    }
  }
}

module mediaRole 'storage-role.bicep' = if (assignStorageRole) {
  name: 'vi-media-role-${uniqueString(videoIndexer.id)}'
  scope: resourceGroup(createStorage ? subscription().subscriptionId : storageIdParts[2], createStorage ? resourceGroup().name : storageIdParts[4])
  params: {
    storageAccountName: storageAccountName
    principalId: videoIndexer.identity.principalId
  }
}

output videoIndexerId string = videoIndexer.id
output videoIndexerPrincipalId string = videoIndexer.identity.principalId
