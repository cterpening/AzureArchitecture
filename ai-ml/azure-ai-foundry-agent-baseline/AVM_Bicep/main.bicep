// =============================================================================
// Azure AI Foundry Agent Service Baseline
// Azure Architecture Center - CAF-aligned Bicep template
// =============================================================================

@description('Project name (lowercase alphanumeric, max 12 chars)')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region (must support Azure AI Foundry)')
param location string = resourceGroup().location

@description('Resource name suffix (auto-generated if empty)')
param resourceSuffix string = ''

@description('Owner tag value')
param owner string = 'AI-Team'

@description('Cost center tag value')
param costCenter string = 'AI-ML'

@description('Log Analytics retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Azure OpenAI SKU')
param openAiSku string = 'S0'

@description('Azure AI Search SKU')
@allowed(['free', 'basic', 'standard', 'standard2', 'standard3'])
param aiSearchSku string = 'basic'

@description('Deploy Azure Container Registry for custom agent images')
param enableAcr bool = false

// =============================================================================
// Variables
// =============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)

var aiHubName = 'aihub-${projectName}-${environment}-${shortSuffix}'
var openAiName = 'oai-${projectName}-${environment}-${shortSuffix}'
var aiSearchName = 'srch-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${shortSuffix}'
var appInsightsName = 'appi-${projectName}-${environment}-${shortSuffix}'
var identityName = 'id-${projectName}-${environment}-${shortSuffix}'
var acrName = 'acr${projectName}${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

// =============================================================================
// User-Assigned Managed Identity
// =============================================================================

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

// =============================================================================
// Log Analytics Workspace
// =============================================================================

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
  }
}

// =============================================================================
// Application Insights
// =============================================================================

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  kind: 'web'
  tags: commonTags
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// =============================================================================
// Storage Account
// =============================================================================

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  kind: 'StorageV2'
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// =============================================================================
// Key Vault
// =============================================================================

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: tenant().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// =============================================================================
// Azure OpenAI
// =============================================================================

module openAiAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'avm-${uniqueString(deployment().name, openAiName, 'openAi')}'
  params: {
    disableLocalAuth: false
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: 'Enabled'
    name: openAiName
    location: location
    tags: commonTags
    kind: 'OpenAI'
    sku: openAiSku
    customSubDomainName: openAiName
    networkAcls: {
      defaultAction: 'Allow'
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource openAi 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: openAiName
}

resource openAiDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-oai-${projectName}-${environment}'
  scope: openAi
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'Audit'
        enabled: true
      }
      {
        category: 'RequestResponse'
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
    openAiAvm
  ]
}

// =============================================================================
// Azure AI Search
// =============================================================================

resource aiSearch 'Microsoft.Search/searchServices@2023-11-01' = {
  name: aiSearchName
  location: location
  tags: commonTags
  sku: {
    name: aiSearchSku
  }
  properties: {
    replicaCount: 1
    partitionCount: 1
    publicNetworkAccess: 'enabled'
  }
}

// =============================================================================
// Azure AI Hub (Machine Learning Workspace)
// =============================================================================

resource aiHub 'Microsoft.MachineLearningServices/workspaces@2024-04-01' = {
  name: aiHubName
  location: location
  kind: 'Hub'
  tags: commonTags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    friendlyName: 'AI Foundry Hub - ${projectName}'
    storageAccount: storage.id
    keyVault: keyVault.id
    applicationInsights: appInsights.id
    primaryUserAssignedIdentity: identity.id
    publicNetworkAccess: 'Enabled'
  }
}

// =============================================================================
// Azure Container Registry (optional)
// =============================================================================

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = if (enableAcr) {
  name: acrName
  location: location
  tags: commonTags
  sku: {
    name: 'Basic'
  }
  properties: {
    adminUserEnabled: false
  }
}

// =============================================================================
// Role Assignments
// =============================================================================

resource roleOpenAiUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(openAi.id, identity.id, 'openai-user')
  scope: openAi
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd'
    )
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    openAiAvm
  ]
}

resource roleSearchContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(aiSearch.id, identity.id, 'search-contributor')
  scope: aiSearch
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '8ebe5a00-799e-43f5-93ac-243d3dce84a7'
    )
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource roleStorageBlobContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, identity.id, 'storage-blob-contributor')
  scope: storage
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
    )
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource roleKeyVaultSecretsUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(keyVault.id, identity.id, 'kv-secrets-user')
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4633458b-17de-408a-b874-0445c86b69e6'
    )
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// =============================================================================
// Outputs
// =============================================================================

output aiHubId string = aiHub.id
output aiHubName string = aiHub.name
output openAiEndpoint string = openAi.properties.endpoint
output aiSearchEndpoint string = 'https://${aiSearch.name}.search.windows.net'
output storageAccountName string = storage.name
output keyVaultUri string = keyVault.properties.vaultUri
output identityClientId string = identity.properties.clientId
output logAnalyticsWorkspaceId string = logAnalytics.id
