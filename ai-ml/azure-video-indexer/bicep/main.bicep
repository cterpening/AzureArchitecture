@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'media-team@example.com'
@description('Cost center')
param costCenter string = 'CC-MEDIA-001'

@description('Resource ID of the Standard general-purpose v2 storage account for Video Indexer.')
param storageAccountId string

var tags = {
  Environment: environment
  Workload: 'videoindexer'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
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
      resourceId: storageAccountId
    }
  }
}

output videoIndexerId string = videoIndexer.id
output videoIndexerPrincipalId string = videoIndexer.identity.principalId
