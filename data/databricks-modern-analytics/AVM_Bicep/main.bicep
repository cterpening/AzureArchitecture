@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'dbx-analytics'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param tenantId string = subscription().tenantId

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
var storageName = 'stdbx${environment}'
var databricksName = 'dbw-${workload}-${environment}'
var lawName = 'law-${workload}-${environment}'
var kvName = 'kv-${workload}-${environment}'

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

// For settings omitted by the original workspace, the variant enables secure cluster connectivity without public compute IPs, uses Standard_GRS for managed storage, and selects the 10.139 managed VNet prefix. The workspace front end remains public. An explicit networking or encryption setting in the original takes precedence.
module databricksAvm 'br/public:avm/res/databricks/workspace:0.12.1' = {
  name: 'avm-${uniqueString(deployment().name, databricksName, 'databricks')}'
  params: {
    name: databricksName
    location: location
    tags: tags
    skuName: 'premium'
    disablePublicIp: true
    managedResourceGroupResourceId: '${subscription().id}/resourceGroups/mrg-${workload}-${environment}'
    enableTelemetry: enableAvmTelemetry
  }
}

resource databricks 'Microsoft.Databricks/workspaces@2023-02-01' existing = {
  name: databricksName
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

resource kv 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: kvName
  location: location
  tags: tags
  properties: {
    tenantId: tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    softDeleteRetentionInDays: 7
    enableRbacAuthorization: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = {
  name: 'default'
  parent: storage
}

resource diagStorage 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-storage'
  scope: blobService
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'StorageRead'
        enabled: true
      }
      {
        category: 'StorageWrite'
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

resource diagKv 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-kv'
  scope: kv
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'AuditEvent'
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

output databricksWorkspaceUrl string = databricks.properties.workspaceUrl
output storageAccountId string = storage.id

@description('Optional Databricks job registration, its managed identity and pipeline configuration.')
param taxiJob {
  identityId: string
  cliVersion: string
  name: string
  clusterId: string
  runAsApplicationId: string
  brokerReceiverObjectId: string?
  configuration: object
}?

module taxiRegistration '../bicep/../../databricks-delta-lake/taxi-stream/registration.json' = if (taxiJob != null) {
  name: 'register-taxi-stream'
  params: {
    location: location
    workspaceHost: databricks.properties.workspaceUrl!
    publisher: loadTextContent('../bicep/../../databricks-delta-lake/taxi-stream/register.py')
    notebook: loadTextContent('../bicep/../../databricks-delta-lake/taxi-stream/pipeline.py')
    settings: taxiJob!
  }
}

output taxiJobId int? = taxiJob != null ? taxiRegistration!.outputs.jobId : null

@description('Optional Unity Catalog name, existing Fabric workspace, storage reader principal and two cloud connections.')
param fabricCatalog {
  workspaceId: string
  storageReaderObjectId: string
  databricksWorkspaceConnectionId: string
  storageConnectionId: string
  catalogName: string
}?

module fabricPublication '../bicep/fabric-publication.bicep' = if (fabricCatalog != null) {
  name: 'smb-fabric-publication'
  params: {
    location: location
    tags: tags
    storageName: storage.name
    connectorName: 'ac-${workload}-${environment}-report'
    readerObjectId: fabricCatalog!.storageReaderObjectId
  }
  dependsOn: [storage]
}

output fabricCatalogContract object = fabricCatalog != null ? {
  workspaceId: fabricCatalog!.workspaceId
  catalogName: fabricCatalog!.catalogName
  databricksWorkspaceConnectionId: fabricCatalog!.databricksWorkspaceConnectionId
  storageConnectionId: fabricCatalog!.storageConnectionId
  accessConnectorId: resourceId('Microsoft.Databricks/accessConnectors', 'ac-${workload}-${environment}-report')
  storageRoot: 'abfss://smb-reporting@${storageName}.dfs.${az.environment().suffixes.storage}/'
} : {}
