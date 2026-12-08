@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'synapse-link'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@secure()
param sqlAdministratorLoginPassword string

var tags = { Environment: environment, Workload: workload, ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification }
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

resource synapseWorkspace 'Microsoft.Synapse/workspaces@2021-06-01' = {
  name: synapseWorkspaceName
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    defaultDataLakeStorage: {
      accountUrl: 'https://${storageName}.dfs.core.windows.net'
      filesystem: 'synapse-fs'
    }
    sqlAdministratorLogin: 'synadmin'
    sqlAdministratorLoginPassword: sqlAdministratorLoginPassword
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
