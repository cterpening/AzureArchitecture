@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DATA-001'

@secure()
param sqlAdministratorLoginPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var storageAccountName = 'stsynapse${environment}${take(uniqueString(resourceGroup().id), 6)}'

var tags = {
  Environment: environment
  Workload: 'synapse'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
  }
}

// The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.
module synapseWorkspaceAvm 'br/public:avm/res/synapse/workspace:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, 'synw-${environment}', 'synapseWorkspace')}'
  params: {
    defaultDataLakeStorageFilesystem: 'synapse-fs'
    accountUrl: storage.properties.primaryEndpoints.dfs
    defaultDataLakeStorageAccountResourceId: storage.id
    name: 'synw-${environment}'
    location: location
    tags: tags
    sqlAdministratorLogin: 'sqladmin'
    sqlAdministratorLoginPassword: sqlAdministratorLoginPassword
    enableTelemetry: enableAvmTelemetry
  }
}

resource synapseWorkspace 'Microsoft.Synapse/workspaces@2021-06-01' existing = {
  name: 'synw-${environment}'
}

output synapseWorkspaceId string = synapseWorkspace.id
output synapsePrincipalId string = synapseWorkspace.identity.principalId
