@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

type ImageServing = {
  foundryName: string
  foundryResourceGroup: string
  @minLength(36)
  @maxLength(36)
  readerPrincipalId: string
}
param imageServing ImageServing?
param enableMetadataSearch bool = false

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Azure OpenAI region')
param openAiLocation string = 'eastus'

@description('Resource suffix')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('AI Search SKU')
@allowed(['basic', 'standard', 'standard2', 'standard3'])
param searchSku string = 'standard'

@description('Enable semantic search')
param enableSemanticSearch bool = true

@description('Owner tag value')
param owner string = 'AI-Team'

@description('Cost center tag value')
param costCenter string = 'AI'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var searchServiceName = 'srch-${projectName}-${environment}-${resourceSuffix}'
var openAiName = 'oai-${projectName}-${environment}-${resourceSuffix}'
var corpusCandidate = 'stcorpus${projectName}${resourceSuffix}'
var storageAccountName = length(corpusCandidate) <= 24 ? corpusCandidate : 'stcorpus${take(projectName, 10)}${take(resourceSuffix, 6)}'
var vaultCandidate = 'kv-${projectName}-${resourceSuffix}'
var keyVaultName = length(vaultCandidate) <= 24 ? vaultCandidate : 'kv-${projectName}-${take(resourceSuffix, 8)}'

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

// Azure AI Search with semantic ranking
resource searchService 'Microsoft.Search/searchServices@2025-05-01' = {
  name: searchServiceName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  sku: {
    name: searchSku
  }
  properties: {
    replicaCount: 1
    partitionCount: 1
    semanticSearch: enableSemanticSearch ? 'standard' : 'disabled'
    ...(imageServing != null || enableMetadataSearch ? { authOptions: { aadOrApiKey: { aadAuthFailureMode: 'http403' } } } : {})
  }
}

// Azure OpenAI for embeddings and completions
resource openAiAccount 'Microsoft.CognitiveServices/accounts@2023-05-01' = {
  name: openAiName
  location: openAiLocation
  tags: commonTags
  kind: 'OpenAI'
  identity: {
    type: 'SystemAssigned'
  }
  sku: {
    name: 'S0'
  }
  properties: {
    customSubDomainName: openAiName
    networkAcls: {
      defaultAction: 'Allow'
    }
    publicNetworkAccess: 'Enabled'
  }
}

// rev B: upgraded from text-embedding-ada-002 v2
resource embeddingDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = {
  name: 'text-embedding-3-large'
  parent: openAiAccount
  sku: {
    name: 'Standard'
    capacity: 30
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'text-embedding-3-large'
      version: '1'
    }
  }
}

// rev B: upgraded from gpt-4 0613 (retired Nov 2025)
resource gpt4Deployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = {
  name: 'gpt-4o'
  parent: openAiAccount
  sku: {
    name: 'Standard'
    capacity: 30
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'gpt-4o'
      version: '2024-11-20'
    }
  }
  dependsOn: [embeddingDeployment]
}

// Storage Account for document corpus
resource corpusStorage 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: storageAccountName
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
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource documentsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${storageAccountName}/default/documents'
  dependsOn: [corpusStorage]
  properties: {
    publicAccess: 'None'
  }
}

// Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// Diagnostic settings
resource searchDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-search-${resourceSuffix}'
  scope: searchService
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'OperationLogs'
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

output searchServiceName string = searchService.name
output searchServiceEndpoint string = 'https://${searchService.name}.search.windows.net'
output openAiEndpoint string = openAiAccount.properties.endpoint
output storageAccountName string = corpusStorage.name
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id

module imageStorage 'image-storage.bicep' = if (imageServing != null) {
  name: 'image-storage'
  params: {
    assetName: 'stfig${take(projectName, 10)}${take(resourceSuffix, 8)}'
    sourceName: corpusStorage.name
    searchName: searchService.name
    searchPrincipal: searchService.identity.principalId
    readerPrincipal: imageServing!.readerPrincipalId
    location: location
    tags: commonTags
  }
  dependsOn: [documentsContainer]
}
module imageFoundryAccess 'image-foundry-access.bicep' = if (imageServing != null) {
  name: 'image-model-access-${uniqueString(resourceGroup().id, searchServiceName)}'
  scope: resourceGroup(imageServing.?foundryResourceGroup ?? resourceGroup().name)
  params: {
    foundryName: imageServing!.foundryName
    searchPrincipal: searchService.identity.principalId
  }
}
output imageSettings object = imageServing == null ? {} : {
  search_endpoint: 'https://${searchService.name}.search.windows.net'
  foundry_endpoint: 'https://${imageServing!.foundryName}.services.ai.azure.com'
  source_storage_id: corpusStorage.id
  asset_storage_id: imageStorage!.outputs.assetId
  asset_endpoint: imageStorage!.outputs.endpoint
}

module fileMetadata 'metadata.bicep' = if (enableMetadataSearch) {
  name: 'file-metadata'
  params: {
    storageName: corpusStorage.name
    searchPrincipal: searchService.identity.principalId
  }
}
output metadataSettings object = enableMetadataSearch ? {
  search_endpoint: 'https://${searchService.name}.search.windows.net'
  storage_id: corpusStorage.id
  blob_endpoint: corpusStorage.properties.primaryEndpoints.blob
  table_endpoint: corpusStorage.properties.primaryEndpoints.table
} : {}
