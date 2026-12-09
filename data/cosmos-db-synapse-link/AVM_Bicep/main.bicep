@description('Project name (max 14 chars, lowercase alphanumeric)')
@maxLength(14)
param projectName string

@description('Deployment environment')
param environment string

@description('Azure region')
param location string

@description('Synapse SQL administrator password')
@secure()
param synapseSqlPassword string

@description('Log Analytics retention in days')
param logRetentionDays int = 30

@description('Workload owner')
param owner string

@description('Cost center')
param costCenter string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = substring(uniqueString(resourceGroup().id, projectName), 0, 6)

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'st${projectName}${resourceSuffix}'
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource synapseFilesystem 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/synapse-fs'
  properties: {
    publicAccess: 'None'
  }
}

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = {
  name: 'cosmos-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  kind: 'GlobalDocumentDB'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    databaseAccountOfferType: 'Standard'
    enableAnalyticalStorage: true
    analyticalStorageConfiguration: {
      schemaType: 'WellDefined'
    }
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
      }
    ]
  }
}

resource analyticsDb 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-04-15' = {
  parent: cosmosAccount
  name: 'analyticsdb'
  properties: {
    resource: {
      id: 'analyticsdb'
    }
  }
}

resource telemetryContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  parent: analyticsDb
  name: 'telemetry'
  properties: {
    resource: {
      id: 'telemetry'
      partitionKey: {
        paths: ['/deviceId']
        kind: 'Hash'
      }
      analyticalStorageTtl: -1
    }
    options: {
      throughput: 400
    }
  }
}

// The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.
module synapseWorkspaceAvm 'br/public:avm/res/synapse/workspace:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, 'syn-${projectName}-${resourceSuffix}', 'synapseWorkspace')}'
  params: {
    managedVirtualNetwork: 'default' == 'default'
    defaultDataLakeStorageFilesystem: 'synapse-fs'
    accountUrl: storageAccount.properties.primaryEndpoints.dfs
    defaultDataLakeStorageAccountResourceId: storageAccount.id
    name: 'syn-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
    sqlAdministratorLogin: 'sqladmin'
    sqlAdministratorLoginPassword: synapseSqlPassword
    enableTelemetry: enableAvmTelemetry
  }
}

resource synapseWorkspace 'Microsoft.Synapse/workspaces@2021-06-01' existing = {
  name: 'syn-${projectName}-${resourceSuffix}'
}

resource cosmosDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-cosmos-${resourceSuffix}'
  scope: cosmosAccount
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'DataPlaneRequests'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'QueryRuntimeStatistics'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
  }
}

output resourceGroupName string = resourceGroup().name
output cosmosdbEndpoint string = cosmosAccount.properties.documentEndpoint
output synapseWorkspaceName string = synapseWorkspace.name
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
