@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'synapse-link'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@secure()
param sqlAdministratorLoginPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}
var storageName = 'stsynapse${environment}'
var synapseWorkspaceName = 'syn-${workload}-${environment}'
var cosmosAccountName = 'cosmos-syn-${workload}-${environment}'

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true
    supportsHttpsTrafficOnly: true
  }
}

// The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.
module synapseWorkspaceAvm 'br/public:avm/res/synapse/workspace:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, synapseWorkspaceName, 'synapseWorkspace')}'
  params: {
    defaultDataLakeStorageFilesystem: 'synapse-fs'
    accountUrl: 'https://${storageName}.dfs.core.windows.net'
    defaultDataLakeStorageAccountResourceId: resourceId('Microsoft.Storage/storageAccounts', storageName)
    name: synapseWorkspaceName
    location: location
    tags: tags
    sqlAdministratorLogin: 'synadmin'
    sqlAdministratorLoginPassword: sqlAdministratorLoginPassword
    enableTelemetry: enableAvmTelemetry
  }
}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = {
  name: cosmosAccountName
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    databaseAccountOfferType: 'Standard'
    enableAnalyticalStorage: true
    consistencyPolicy: { defaultConsistencyLevel: 'Session' }
    locations: [
      { locationName: location, failoverPriority: 0 }
    ]
  }
}
