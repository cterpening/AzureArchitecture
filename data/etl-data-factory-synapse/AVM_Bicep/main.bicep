@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'etl-adf-syn'
param owner string = 'platform-team'
param costCenter string = 'CC-001'

type warehouseTarget = {
  @minLength(1)
  server: string
  @minLength(1)
  database: string
  @minLength(1)
  integrationRuntime: string?
}

@description('Existing Azure SQL database for the optional incremental sales warehouse pipeline.')
param salesWarehouse warehouseTarget?

type financeTarget = {
  @minLength(1)
  sourceServer: string
  @minLength(1)
  sourceDatabase: string
  @minLength(1)
  sourceUsername: string
  @minLength(1)
  sourcePasswordSecret: string
  @minLength(1)
  keyVaultUrl: string
  @minLength(1)
  databricksUrl: string
  @minLength(1)
  databricksWorkspaceId: string
  @minLength(1)
  databricksClusterId: string
  @minLength(1)
  notebookPath: string
  @minLength(1)
  servingServer: string
  @minLength(1)
  servingDatabase: string
  @minLength(1)
  cloudRuntime: string?
}

@description('Existing SQL source, Key Vault, Azure Databricks and Azure SQL serving database for the optional landing-zone pipeline.')
param financeBaseline financeTarget?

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

resource warehouseService 'Microsoft.DataFactory/factories/linkedservices@2018-06-01' = if (salesWarehouse != null) {
  parent: adf
  dependsOn: [adfAvm]
  name: 'SalesWarehouseSql'
  properties: {
    type: 'AzureSqlDatabase'
    typeProperties: {
      server: salesWarehouse!.server
      database: salesWarehouse!.database
      authenticationType: 'SystemAssignedManagedIdentity'
      encrypt: 'mandatory'
      trustServerCertificate: false
    }
    connectVia: {
      type: 'IntegrationRuntimeReference'
      referenceName: salesWarehouse.?integrationRuntime ?? 'AutoResolveIntegrationRuntime'
    }
  }
}

resource warehousePipeline 'Microsoft.DataFactory/factories/pipelines@2018-06-01' = if (salesWarehouse != null) {
  parent: adf
  name: 'LoadSalesWarehouse'
  properties: {
    concurrency: 1
    parameters: {
      batchId: {
        type: 'String'
        defaultValue: ''
      }
    }
    activities: loadJsonContent('../warehouse/activities.json')
  }
  dependsOn: [warehouseService]
}

resource financeRawWriter 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (financeBaseline != null) {
  name: guid(rawFs.id, adf.id, 'finance-raw-writer')
  dependsOn: [adfAvm]
  scope: rawFs
  properties: {
    principalId: adf.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
  }
}

resource financeCuratedReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (financeBaseline != null) {
  name: guid(curatedFs.id, adf.id, 'finance-curated-reader')
  dependsOn: [adfAvm]
  scope: curatedFs
  properties: {
    principalId: adf.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
  }
}

module financeDeployment '../finance-baseline/factory.json' = if (financeBaseline != null) {
  name: take('${adf.name}-finance', 64)
  params: {
    factoryName: adf.name
    storageName: storage.name
    config: financeBaseline!
  }
  dependsOn: [adfAvm, rawFs, curatedFs]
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
