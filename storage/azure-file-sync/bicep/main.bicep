@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'storage-team@example.com'
@description('Cost center')
param costCenter string = 'CC-STG-001'

var tags = {
  Environment: environment
  Workload: 'file-sync'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'stfilesync${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource fileShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-01-01' = {
  name: '${storageAccount.name}/default/share-sync'
  properties: {
    shareQuota: 50
  }
}

resource storageSync 'Microsoft.StorageSync/storageSyncServices@2022-06-01' = {
  name: 'storagesync-${environment}'
  location: location
  tags: tags
  properties: {
    incomingTrafficPolicy: 'AllowAllTraffic'
  }
}

resource syncGroup 'Microsoft.StorageSync/storageSyncServices/syncGroups@2022-06-01' = {
  parent: storageSync
  name: 'sync-group-main'
  properties: {}
}

output storageSyncId string = storageSync.id
