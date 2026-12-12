// Azure AI Document Intelligence (formerly Form Recognizer)
// Deploys Document Intelligence with Storage, Key Vault, and managed identity

targetScope = 'resourceGroup'

@description('Project name (lowercase alphanumeric, max 12)')
@maxLength(12)
param projectName string

type CustomModel = {
  @minLength(1)
  @maxLength(49)
  modelId: string?
}
param customModel CustomModel?

@description('Environment name')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Document Intelligence SKU')
@allowed(['F0', 'S0'])
param docIntelSku string = 'S0'

@description('Log Analytics retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(resourceGroup().id, projectName, environment)
var shortSuffix = substring(suffix, 0, 6)
var docIntelName = 'docintel-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'
var kvName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logName = 'log-${projectName}-${environment}-${shortSuffix}'
var identityName = 'id-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storage
  name: 'default'
}

resource documentsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'documents'
  properties: {
    publicAccess: 'None'
  }
}

resource resultsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'results'
  properties: {
    publicAccess: 'None'
  }
}

// Azure AI Document Intelligence (FormRecognizer kind)
module docIntelAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'avm-${uniqueString(deployment().name, docIntelName, 'docIntel')}'
  params: {
    disableLocalAuth: false
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: 'Enabled'
    name: docIntelName
    location: location
    tags: commonTags
    kind: 'FormRecognizer'
    managedIdentities: {
      systemAssigned: customModel != null
      userAssignedResourceIds: [
        identity.id
      ]
    }
    sku: docIntelSku
    customSubDomainName: docIntelName
    enableTelemetry: enableAvmTelemetry
  }
}

resource docIntel 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: docIntelName
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: kvName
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
    enablePurgeProtection: true
  }
}

// Storage Blob Data Contributor for managed identity
var storageBlobContributorRoleId = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
resource storageBlobContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, identity.id, storageBlobContributorRoleId)
  scope: storage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageBlobContributorRoleId)
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource docIntelDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-docintel'
  scope: docIntel
  properties: {
    workspaceId: logWorkspace.id
    logs: [
      {
        category: 'Audit'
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
    docIntelAvm
  ]
}

type objectOcrSettings = {
  documentReaderId: string
}
@description('Deploy the matching Function and grant Read access to the Power Automate reader identity.')
param objectOcr objectOcrSettings?

module matcher '../bicep/object-ocr.bicep' = if (objectOcr != null) {
  name: 'object-text-matcher'
  params: { accountName: docIntel.name, sourceStorageName: storage.name, readerId: objectOcr!.documentReaderId, location: location, tags: commonTags }
  dependsOn: [docIntelAvm]
}
output objectMatchUrl string = objectOcr != null ? matcher!.outputs.url : ''

output resourceGroupName string = resourceGroup().name
output documentIntelligenceEndpoint string = docIntel.properties.endpoint
output documentIntelligenceId string = docIntel.id
output storageAccountName string = storage.name
output managedIdentityClientId string = identity.properties.clientId

module custom '../bicep/custom-model.bicep' = if (customModel != null) {
  name: 'custom-document-model'
  params: {
    storageName: storage.name
    accountName: docIntel.name
    trainingPrincipal: docIntel.identity.principalId
    modelId: customModel.?modelId ?? ''
    location: location
    tags: commonTags
  }
  dependsOn: [documentsContainer, resultsContainer, docIntelAvm]
}
output modelSettings object = customModel != null
  ? {
      blob_endpoint: storage.properties.primaryEndpoints.blob
      document_endpoint: docIntel.properties.endpoint
    }
  : {}
