@description('Azure region for all resources.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'srch'

@description('Owner tag value.')
param owner string = 'ai-platform-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('Azure AI Search SKU.')
@allowed(['basic', 'standard', 'standard2', 'standard3'])
param searchSku string = 'standard'

@description('Number of replicas.')
param replicaCount int = 1

@description('Number of partitions.')
param partitionCount int = 1

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var searchServiceName = 'srch-${workload}-${environment}'
var storageAccountName = take(toLower(replace('st${workload}${environment}', '-', '')), 24)
var identityName = 'id-${workload}-${environment}'
var containerName = 'documents'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource managedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: tags
}

module searchServiceAvm 'br/public:avm/res/search/search-service:0.13.1' = {
  name: 'searchService-${uniqueString(deployment().name)}'
  params: {
    name: searchServiceName
    location: location
    tags: tags
    sku: searchSku
    managedIdentities: {
      systemAssigned: true
      userAssignedResourceIds: [
        managedIdentity.id
      ]
    }
    replicaCount: replicaCount
    partitionCount: partitionCount
    semanticSearch: 'free'
    disableLocalAuth: false
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource searchService 'Microsoft.Search/searchServices@2025-05-01' existing = {
  name: searchServiceName
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
}

resource container 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: containerName
  properties: {
    publicAccess: 'None'
  }
}

// RBAC: search system identity → Storage Blob Data Reader
resource searchStorageRbac 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, searchService.id, 'Storage Blob Data Reader')
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
    principalId: searchService.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [searchServiceAvm]
}

output searchServiceName string = searchServiceAvm.outputs.name
output searchServiceEndpoint string = 'https://${searchServiceAvm.outputs.name}.search.windows.net'
output storageAccountName string = storageAccount.name
output managedIdentityPrincipalId string = managedIdentity.properties.principalId
