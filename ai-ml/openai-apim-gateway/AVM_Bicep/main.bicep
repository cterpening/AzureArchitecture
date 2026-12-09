@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Azure OpenAI region (must support OpenAI)')
param openAiLocation string = 'eastus'

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

param enableMonitoring bool = true

@description('Opt in to logging up to 4096 bytes each of prompts and completions when monitoring is enabled.')
param captureMessageContent bool = false

@description('Log retention in days')
param logRetentionDays int = 30

@description('APIM SKU')
param apimSku string = 'Developer'

@description('APIM capacity')
param apimCapacity int = 1

@description('APIM publisher name')
param apimPublisherName string = 'Platform Team'

@description('APIM publisher email')
param apimPublisherEmail string = 'platform@example.com'

@description('GPT-4 capacity in thousands of TPM')
param openAiCapacityTpm int = 30

@description('Per-subscription token limit per minute')
@minValue(1)
param tokenLimitPerMinute int = 10000

@description('Owner tag value')
param owner string = 'AI-Team'

@description('Cost center tag value')
param costCenter string = 'AI'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var appInsightsName = 'appi-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = take('kv-${projectName}-${resourceSuffix}', 24)
var openAiName = 'oai-${projectName}-${environment}-${resourceSuffix}'
var apimName = 'apim-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics + App Insights
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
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

resource appInsights 'Microsoft.Insights/components@2020-02-02' = if (enableMonitoring) {
  name: appInsightsName
  location: location
  kind: 'web'
  tags: commonTags
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics!.id
  }
}

// ---------------------------------------------------------------------------
// Key Vault
// ---------------------------------------------------------------------------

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

// ---------------------------------------------------------------------------
// Azure OpenAI
// ---------------------------------------------------------------------------

module openAiAccountAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'avm-${uniqueString(deployment().name, openAiName, 'openAiAccount')}'
  params: {
    disableLocalAuth: false
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: 'Enabled'
    name: openAiName
    location: openAiLocation
    tags: commonTags
    kind: 'OpenAI'
    managedIdentities: {
      systemAssigned: true
    }
    sku: 'S0'
    customSubDomainName: openAiName
    networkAcls: {
      defaultAction: 'Allow'
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource openAiAccount 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: openAiName
}

// rev B: upgraded from gpt-4 0613 (retired Nov 2025)
resource gpt4Deployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = {
  name: 'gpt-4o'
  parent: openAiAccount
  sku: {
    name: 'Standard'
    capacity: openAiCapacityTpm
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'gpt-4o'
      version: '2024-11-20'
    }
  }
  dependsOn: [
    openAiAccountAvm
  ]
}

// ---------------------------------------------------------------------------
// API Management
// ---------------------------------------------------------------------------

resource apim 'Microsoft.ApiManagement/service@2022-08-01' = {
  name: apimName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  sku: {
    name: apimSku
    capacity: apimCapacity
  }
  properties: {
    publisherName: apimPublisherName
    publisherEmail: apimPublisherEmail
  }
}

resource namedValueEndpoint 'Microsoft.ApiManagement/service/namedValues@2022-08-01' = {
  name: 'openai-endpoint'
  parent: apim
  properties: {
    displayName: 'openai-endpoint'
    value: openAiAccount.properties.endpoint
    secret: false
  }
  dependsOn: [
    openAiAccountAvm
  ]
}

resource openAiApi 'Microsoft.ApiManagement/service/apis@2022-08-01' = {
  name: 'azure-openai'
  parent: apim
  properties: {
    displayName: 'Azure OpenAI API'
    path: 'openai'
    protocols: ['https']
    subscriptionRequired: true
    serviceUrl: uri(openAiAccount.properties.endpoint, '/openai')
    apiType: 'http'
  }
  dependsOn: [
    openAiAccountAvm
  ]
}

// A versionless Key Vault named value picks up new Azure OpenAI key versions.
resource apimKvRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(keyVault.id, apim.id, 'Key Vault Secrets User')
  scope: keyVault
  properties: {
    principalId: apim.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4633458b-17de-408a-b874-0445c86b69e6'
    )
  }
}
resource backendSecret 'Microsoft.KeyVault/vaults/secrets@2023-02-01' = {
  parent: keyVault
  name: 'openai-api-key'
  properties: { value: openAiAccount.listKeys().key1 }
  dependsOn: [
    openAiAccountAvm
  ]
}
resource namedValueKey 'Microsoft.ApiManagement/service/namedValues@2024-05-01' = {
  parent: apim
  name: 'openai-api-key'
  properties: {
    displayName: 'openai-api-key'
    secret: true
    keyVault: { secretIdentifier: uri(keyVault.properties.vaultUri, 'secrets/${backendSecret.name}') }
  }
  dependsOn: [apimKvRole]
}

resource apiPolicy 'Microsoft.ApiManagement/service/apis/policies@2022-08-01' = {
  name: 'policy'
  parent: openAiApi
  properties: {
    format: 'rawxml'
    value: replace(loadTextContent('../bicep/../gateway-policy.xml'), '__TOKEN_LIMIT__', string(tokenLimitPerMinute))
  }
  dependsOn: [namedValueKey]
}
resource chat 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = {
  name: 'chatcompletions_create'
  parent: openAiApi
  properties: {
    displayName: 'Create chat completion'
    method: 'POST'
    urlTemplate: '/deployments/{deployment-id}/chat/completions'
    templateParameters: [{ name: 'deployment-id', type: 'string', required: true }]
    request: { queryParameters: [{ name: 'api-version', type: 'string', required: true }] }
  }
  dependsOn: [apiPolicy]
}
// ---------------------------------------------------------------------------
@minLength(36)
@maxLength(36)
type applicationGuid = string

@sealed()
type externalEntraConfig = {
  tenantId: applicationGuid
  audience: applicationGuid
  clientId: applicationGuid
}

@description('External tenant, API audience and permitted client application GUIDs. Null leaves /openai-entra disabled.')
param externalEntra externalEntraConfig?

var externalPolicyText = loadTextContent('../bicep/../entra-policy.xml')
var externalPolicyTenant = replace(
  externalPolicyText,
  '__TENANT_ID__',
  uriComponent(toLower(externalEntra.?tenantId ?? ''))
)
var externalPolicyAudience = replace(
  externalPolicyTenant,
  '__AUDIENCE__',
  uriComponent(toLower(externalEntra.?audience ?? ''))
)
var externalPolicyClient = replace(
  externalPolicyAudience,
  '__CLIENT_ID__',
  uriComponent(toLower(externalEntra.?clientId ?? ''))
)

resource apimInferenceRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (externalEntra != null) {
  scope: openAiAccount
  name: guid(openAiAccount.id, apim.id, 'Cognitive Services OpenAI User')
  properties: {
    principalId: apim.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd'
    )
  }
  dependsOn: [
    openAiAccountAvm
  ]
}

resource entraApi 'Microsoft.ApiManagement/service/apis@2024-05-01' = if (externalEntra != null) {
  parent: apim
  name: 'azure-openai-entra'
  properties: {
    displayName: 'Azure OpenAI with external Entra authentication'
    path: 'openai-entra'
    protocols: ['https']
    subscriptionRequired: false
    serviceUrl: uri(openAiAccount.properties.endpoint, '/openai')
    apiType: 'http'
  }
  dependsOn: [
    openAiAccountAvm
  ]
}

resource entraPolicy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = if (externalEntra != null) {
  parent: entraApi
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: replace(externalPolicyClient, '__TOKEN_LIMIT__', string(tokenLimitPerMinute))
  }
  dependsOn: [apimInferenceRole]
}

resource entraChat 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = if (externalEntra != null) {
  parent: entraApi
  name: 'chatcompletions_create'
  properties: {
    displayName: 'Create a chat completion with an application token'
    method: 'POST'
    urlTemplate: '/deployments/gpt-4o/chat/completions'
    request: { queryParameters: [{ name: 'api-version', type: 'string', required: true }] }
  }
  dependsOn: [entraPolicy]
}

@sealed()
type modelRoutingConfig = {
  @minLength(1)
  modelName: string
  @minLength(1)
  modelVersion: string
  @minValue(1)
  capacityTpmThousands: int
  canarySubscriptionId: applicationGuid
  useCandidate: bool?
}

@description('Optional same-account candidate deployment and APIM subscription route. Omit useCandidate to stage it on primary traffic.')
param modelRouting modelRoutingConfig?

var routingPolicyText = loadTextContent('../bicep/../model-routing-policy.xml')
var routingPolicyActivation = replace(
  routingPolicyText,
  '__CANARY_ENABLED__',
  (modelRouting.?useCandidate ?? false) ? 'true' : 'false'
)

resource modelRoutingPolicy 'Microsoft.ApiManagement/service/apis/operations/policies@2024-05-01' = if (modelRouting != null) {
  parent: chat
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: replace(
      routingPolicyActivation,
      '__CANARY_SUBSCRIPTION__',
      uriComponent(toLower(modelRouting.?canarySubscriptionId ?? ''))
    )
  }
}

resource candidateDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = if (modelRouting != null) {
  parent: openAiAccount
  name: 'chat-candidate'
  sku: {
    name: 'Standard'
    capacity: modelRouting!.capacityTpmThousands
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: modelRouting!.modelName
      version: modelRouting!.modelVersion
    }
  }
  dependsOn: [modelRoutingPolicy, gpt4Deployment, openAiAccountAvm]
}

// Diagnostic settings
// ---------------------------------------------------------------------------

resource apimDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'diag-apim-${resourceSuffix}'
  scope: apim
  properties: {
    workspaceId: logAnalytics!.id
    logAnalyticsDestinationType: 'Dedicated'
    logs: [
      {
        category: 'GatewayLlmLogs'
        enabled: true
      }
      {
        category: 'GatewayLogs'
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

resource openAiDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'diag-oai-${resourceSuffix}'
  scope: openAiAccount
  properties: {
    workspaceId: logAnalytics!.id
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
    openAiAccountAvm
  ]
}

// ---------------------------------------------------------------------------
var httpLogSettings = loadJsonContent('../bicep/../http-log-settings.json')
var messageCapture = { messages: 'all', maxSizeInBytes: 4096 }
resource monitorLogger 'Microsoft.ApiManagement/service/loggers@2024-05-01' = if (enableMonitoring) {
  parent: apim
  name: 'azuremonitor'
  properties: { loggerType: 'azureMonitor', isBuffered: false }
}
resource llmDiagnostic 'Microsoft.ApiManagement/service/apis/diagnostics@2025-03-01-preview' = if (enableMonitoring) {
  parent: openAiApi
  name: 'azuremonitor'
  properties: {
    loggerId: monitorLogger!.id
    alwaysLog: 'allErrors'
    verbosity: 'information'
    logClientIp: false
    sampling: { samplingType: 'fixed', percentage: 100 }
    frontend: httpLogSettings
    backend: httpLogSettings
    largeLanguageModel: union(
      { logs: 'enabled' },
      captureMessageContent ? { requests: messageCapture, responses: messageCapture } : {}
    )
  }
}
var queries = [
  {
    name: 'usage'
    label: 'Token usage by APIM subscription and model'
    query: loadTextContent('../bicep/../queries/usage.kql')
  }
  {
    name: 'gateway-health'
    label: 'Gateway throttling and latency'
    query: loadTextContent('../bicep/../queries/gateway-health.kql')
  }
]
resource savedQueries 'Microsoft.OperationalInsights/workspaces/savedSearches@2020-08-01' = [
  for q in queries: if (enableMonitoring) {
    parent: logAnalytics
    name: 'openai-${q.name}'
    properties: { category: 'OpenAI gateway', displayName: q.label, query: q.query, version: 1 }
  }
]

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output apimGatewayUrl string = apim.properties.gatewayUrl
output openAiEndpoint string = openAiAccount.properties.endpoint
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = enableMonitoring ? logAnalytics!.id : ''
