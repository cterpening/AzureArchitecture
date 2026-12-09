// =============================================================================
// Azure AI Foundry RAG with Azure AI Search
// Azure Architecture Center - CAF-aligned Bicep template
// =============================================================================

@description('Project name (lowercase alphanumeric, max 12 chars)')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource name suffix')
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

@description('Azure AI Search tier')
@allowed(['free', 'basic', 'standard', 'standard2', 'standard3'])
param aiSearchSku string = 'standard'

@description('AI Search semantic search tier')
@allowed(['free', 'standard'])
param semanticSearchSku string = 'free'

@description('Deploy Azure Functions RAG orchestrator')
param deployFunctionApp bool = true

// =============================================================================
// Variables
// =============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)

var openAiName = 'oai-${projectName}-${environment}-${shortSuffix}'
var aiSearchName = 'srch-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${shortSuffix}'
var appInsightsName = 'appi-${projectName}-${environment}-${shortSuffix}'
var identityName = 'id-${projectName}-${environment}-${shortSuffix}'
var funcPlanName = 'asp-${projectName}-${environment}-${shortSuffix}'
var funcAppName = 'func-${projectName}-${environment}-${shortSuffix}'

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

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storage
  name: 'default'
  properties: {
    isVersioningEnabled: true
  }
}

resource documentsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'documents'
  properties: {
    publicAccess: 'None'
  }
}

resource chunksContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'chunks'
  properties: {
    publicAccess: 'None'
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
  name: 'openAi-${uniqueString(deployment().name)}'
  params: {
    name: openAiName
    location: location
    tags: commonTags
    sku: openAiSku
    kind: 'OpenAI'
    customSubDomainName: openAiName
    publicNetworkAccess: 'Enabled'
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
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
  dependsOn: [openAiAvm]
}

// =============================================================================
// Azure AI Search
// =============================================================================

module aiSearchAvm 'br/public:avm/res/search/search-service:0.13.1' = {
  name: 'aiSearch-${uniqueString(deployment().name)}'
  params: {
    name: aiSearchName
    location: location
    tags: commonTags
    sku: aiSearchSku
    replicaCount: 1
    partitionCount: 1
    semanticSearch: semanticSearchSku
    publicNetworkAccess: 'Enabled'
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource aiSearch 'Microsoft.Search/searchServices@2023-11-01' existing = {
  name: aiSearchName
}

resource searchDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-srch-${projectName}-${environment}'
  scope: aiSearch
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
  dependsOn: [aiSearchAvm]
}

// =============================================================================
// Azure Functions RAG Orchestrator (optional)
// =============================================================================

resource funcPlan 'Microsoft.Web/serverfarms@2023-01-01' = if (deployFunctionApp) {
  name: funcPlanName
  location: location
  tags: commonTags
  kind: 'functionapp'
  sku: {
    name: 'Y1'
    tier: 'Dynamic'
  }
  properties: {
    reserved: true
  }
}

resource funcApp 'Microsoft.Web/sites@2023-01-01' = if (deployFunctionApp) {
  name: funcAppName
  location: location
  kind: 'functionapp,linux'
  tags: commonTags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    serverFarmId: deployFunctionApp ? funcPlan.id : ''
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'Python|3.11'
      appSettings: [
        {
          name: 'OPENAI_ENDPOINT'
          value: openAi.properties.endpoint
        }
        {
          name: 'OPENAI_API_VERSION'
          value: '2024-02-01'
        }
        {
          name: 'SEARCH_ENDPOINT'
          value: 'https://${aiSearch.name}.search.windows.net'
        }
        {
          name: 'AZURE_CLIENT_ID'
          value: identity.properties.clientId
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'python'
        }
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: appInsights.properties.InstrumentationKey
        }
      ]
    }
  }
  dependsOn: [
    aiSearchAvm
    openAiAvm]
}

// =============================================================================
// Role Assignments
// =============================================================================

resource roleOpenAiUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(openAi.id, identity.id, 'openai-user')
  scope: openAi
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd')
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [openAiAvm]
}

resource roleSearchIndexContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(aiSearch.id, identity.id, 'search-index-contributor')
  scope: aiSearch
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '8ebe5a00-799e-43f5-93ac-243d3dce84a7')
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [aiSearchAvm]
}

resource roleStorageBlobContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, identity.id, 'storage-blob-contributor')
  scope: storage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource roleKeyVaultSecretsUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(keyVault.id, identity.id, 'kv-secrets-user')
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// =============================================================================
// Outputs
// =============================================================================

output openAiEndpoint string = openAiAvm.outputs.endpoint
output aiSearchEndpoint string = 'https://${aiSearchAvm.outputs.name}.search.windows.net'
output storageAccountName string = storage.name
output keyVaultUri string = keyVault.properties.vaultUri
output identityClientId string = identity.properties.clientId
output logAnalyticsWorkspaceId string = logAnalytics.id
output functionAppUrl string = deployFunctionApp ? 'https://${funcApp!.properties.defaultHostName}' : ''
