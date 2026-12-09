@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'etl-adf-syn'
param owner string = 'platform-team'
param costCenter string = 'CC-001'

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
  DataClassification: 'Confidential'
}
var storageName = 'stadl${environment}'
var adfName = 'adf-${workload}-${environment}'
var synapseName = 'syn-${workload}-${environment}'
var lawName = 'law-${workload}-${environment}'

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    isHnsEnabled: true
    supportsHttpsTrafficOnly: true
  }
}

resource rawFs 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageName}/default/raw'
  dependsOn: [storage]
  properties: {
    publicAccess: 'None'
  }
}

resource curatedFs 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageName}/default/curated'
  dependsOn: [storage]
  properties: {
    publicAccess: 'None'
  }
}

module adfAvm 'br/public:avm/res/data-factory/factory:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, adfName, 'adf')}'
  params: {
    name: adfName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource adf 'Microsoft.DataFactory/factories@2018-06-01' existing = {
  name: adfName
}

resource synapseWorkspace 'Microsoft.Synapse/workspaces@2021-06-01' = {
  name: synapseName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    defaultDataLakeStorage: {
      accountUrl: 'https://${storageName}.dfs.core.windows.net'
      filesystem: 'curated'
    }
    sqlAdministratorLogin: 'synadmin'
    sqlAdministratorLoginPassword: sqlAdministratorLoginPassword
  }
}

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource diagAdf 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-adf'
  scope: adf
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'ActivityRuns'
        enabled: true
      }
      {
        category: 'PipelineRuns'
        enabled: true
      }
      {
        category: 'TriggerRuns'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    adfAvm
  ]
}

resource diagSynapse 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-synapse'
  scope: synapseWorkspace
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'SynapseRbacOperations'
        enabled: true
      }
      {
        category: 'GatewayApiRequests'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output adfId string = adf.id
output synapseWorkspaceId string = synapseWorkspace.id
