@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('OpenAI account region with regional Standard capacity for the selected vision model')
param openAiLocation string = 'eastus'

@description('Azure OpenAI vision model ID. GPT-5.1 is the suggested replacement for GPT-4o.')
@minLength(1)
param modelName string = 'gpt-5.1'

@description('Dated version of the selected Azure OpenAI model')
@minLength(1)
param modelVersion string = '2025-11-13'

@description('Deployment name used by clients. The default preserves the original deployment address.')
@minLength(1)
param deploymentName string = 'gpt-4o'

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Regional Standard capacity units for the selected model')
param gpt4oCapacityTpm int = 10

@description('APIM SKU: Developer, Basic, Standard, Premium')
@allowed(['Developer', 'Basic', 'Standard', 'Premium'])
param apimSku string = 'Developer'

@description('APIM publisher name')
param apimPublisherName string = 'Platform Team'

@description('APIM publisher email')
param apimPublisherEmail string = 'platform@example.com'

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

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
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var storageName = 'st${projectName}${resourceSuffix}'
var openAiName = 'oai-${projectName}-${environment}-${resourceSuffix}'
var visionName = 'cv-${projectName}-${environment}-${resourceSuffix}'
var speechName = 'spch-${projectName}-${environment}-${resourceSuffix}'
var apimName = 'apim-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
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
    sku: { family: 'A', name: 'standard' }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// Storage Account
// ---------------------------------------------------------------------------

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

// ---------------------------------------------------------------------------
// Azure OpenAI vision and language model
// ---------------------------------------------------------------------------

module openAiAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'openAi-${uniqueString(deployment().name)}'
  params: {
    name: openAiName
    location: openAiLocation
    tags: commonTags
    sku: 'S0'
    managedIdentities: { systemAssigned: true }
    kind: 'OpenAI'
    customSubDomainName: 'oai-${projectName}-${resourceSuffix}'
    networkAcls: {
      defaultAction: 'Allow'
    }
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource openAi 'Microsoft.CognitiveServices/accounts@2023-10-01-preview' existing = {
  name: openAiName
}

resource visionDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-10-01-preview' = {
  name: deploymentName
  parent: openAi
  sku: {
    name: 'Standard'
    capacity: gpt4oCapacityTpm
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: modelName
      version: modelVersion
    }
  }
  dependsOn: [openAiAvm]
}

// ---------------------------------------------------------------------------
// Azure AI Vision (Computer Vision)
// ---------------------------------------------------------------------------

module visionAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'vision-${uniqueString(deployment().name)}'
  params: {
    name: visionName
    location: location
    tags: commonTags
    sku: 'S1'
    kind: 'ComputerVision'
    customSubDomainName: 'cv-${projectName}-${resourceSuffix}'
    networkAcls: {
      defaultAction: 'Allow'
    }
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

// ---------------------------------------------------------------------------
// Azure AI Speech
// ---------------------------------------------------------------------------

module speechAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'speech-${uniqueString(deployment().name)}'
  params: {
    name: speechName
    location: location
    tags: commonTags
    sku: 'S0'
    kind: 'SpeechServices'
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

// ---------------------------------------------------------------------------
// APIM — unified AI gateway
// ---------------------------------------------------------------------------

resource apim 'Microsoft.ApiManagement/service@2023-03-01-preview' = {
  name: apimName
  location: location
  tags: commonTags
  sku: {
    name: apimSku
    capacity: 1
  }
  identity: { type: 'SystemAssigned' }
  properties: {
    publisherEmail: apimPublisherEmail
    publisherName: apimPublisherName
  }
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource openAiDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-oai-${resourceSuffix}'
  scope: openAi
  properties: {
    workspaceId: logAnalytics.id
    logs: [{ category: 'Audit', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
  dependsOn: [openAiAvm]
}

resource apimDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-apim-${resourceSuffix}'
  scope: apim
  properties: {
    workspaceId: logAnalytics.id
    logs: [{ category: 'GatewayLogs', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output openAiEndpoint string = openAiAvm.outputs.endpoint
output openAiDeploymentName string = deploymentName
output visionEndpoint string = visionAvm.outputs.endpoint
output speechEndpoint string = speechAvm.outputs.endpoint
output apimGatewayUrl string = apim.properties.gatewayUrl
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalytics.id
