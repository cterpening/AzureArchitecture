@description('Project name used for resource naming')
@minLength(3)
@maxLength(12)
param projectName string = 'datalake'

@description('Environment name')
@allowed([
  'dev'
  'test'
  'stage'
  'prod'
])
param environment string = 'dev'

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Resource suffix for unique naming')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Storage account replication type')
@allowed([
  'LRS'
  'GRS'
  'RAGRS'
  'ZRS'
  'GZRS'
  'RAGZRS'
])
param storageReplicationType string = 'LRS'

@description('Default access tier for the storage account')
@allowed([
  'Hot'
  'Cool'
])
param storageAccessTier string = 'Hot'

@description('Logical data lake containers to create')
param containerNames array = [
  'raw'
  'curated'
  'consumption'
  'archive'
]

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Deploy an Azure Key Vault for related secret storage')
param enableKeyVault bool = true

@description('Additional tags to apply to resources')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  Project: projectName
  Solution: 'data-lake-with-azure-data-lake-storage'
})

var storageAccountName = 'st${projectName}${environment}${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var applicationInsightsName = 'appi-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${resourceSuffix}'

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: take(storageAccountName, 24)
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_${storageReplicationType}'
  }
  kind: 'StorageV2'
  properties: {
    accessTier: storageAccessTier
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

resource blobServices 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    // Gen2 accounts use hierarchical namespaces, which support soft delete.
    isVersioningEnabled: false
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
    containerDeleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}

module dataLakeContainersAvm 'br/public:avm/res/storage/storage-account/blob-service/container:0.3.5' = [
  for containerName in containerNames: {
    name: 'avm-${uniqueString(deployment().name, containerName, 'dataLakeContainers')}'
    params: {
      storageAccountName: storageAccount.name
      name: containerName
      publicAccess: 'None'
      enableTelemetry: enableAvmTelemetry
    }
    dependsOn: [
      blobServices
    ]
  }
]

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: applicationInsightsName
  location: location
  tags: commonTags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = if (enableKeyVault) {
  name: take(keyVaultName, 24)
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    publicNetworkAccess: 'Enabled'
  }
}

output storageAccountName string = storageAccount.name
output primaryDfsEndpoint string = storageAccount.properties.primaryEndpoints.dfs
output containerNamesOutput array = containerNames
output logAnalyticsWorkspaceName string = logAnalytics.name
output applicationInsightsName string = appInsights.name
output keyVaultName string = enableKeyVault ? keyVault.name : ''
