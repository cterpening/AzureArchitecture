// LLM Fine-Tuning on Azure AI Foundry
// AI Foundry Hub + Azure OpenAI + ADLS Gen2 + ACR + Key Vault

targetScope = 'resourceGroup'

@description('Project name (lowercase alphanumeric, max 10)')
@maxLength(10)
param projectName string

@description('Environment name')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region (fine-tuning available in limited regions)')
param location string = resourceGroup().location

@description('Azure OpenAI SKU')
@allowed(['S0'])
param openaiSku string = 'S0'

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

var hubName = 'aihub-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'
var acrName = 'acr${projectName}${shortSuffix}'
var kvName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logName = 'log-${projectName}-${environment}-${shortSuffix}'
var appiName = 'appi-${projectName}-${environment}-${shortSuffix}'
var openaiName = 'oai-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appiName
  location: location
  tags: commonTags
  kind: 'other'
  properties: {
    Application_Type: 'other'
    WorkspaceResourceId: logWorkspace.id
  }
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-01-01-preview' = {
  name: acrName
  location: location
  tags: commonTags
  sku: { name: 'Basic' }
  properties: { adminUserEnabled: false }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: kvName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enablePurgeProtection: true
  }
}

module openaiAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'avm-${uniqueString(deployment().name, openaiName, 'openai')}'
  params: {
    disableLocalAuth: false
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: 'Enabled'
    name: openaiName
    location: location
    tags: commonTags
    kind: 'OpenAI'
    managedIdentities: {
      systemAssigned: true
    }
    sku: openaiSku
    customSubDomainName: openaiName
    enableTelemetry: enableAvmTelemetry
  }
}

resource openai 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: openaiName
}

resource aiHub 'Microsoft.MachineLearningServices/workspaces@2023-10-01' = {
  name: hubName
  location: location
  tags: commonTags
  kind: 'Hub'
  identity: { type: 'SystemAssigned' }
  properties: {
    friendlyName: '${projectName} Fine-Tuning Hub'
    storageAccount: storage.id
    keyVault: keyVault.id
    applicationInsights: appInsights.id
    containerRegistry: acr.id
    publicNetworkAccess: 'Enabled'
  }
}

output aiHubName string = aiHub.name
output openaiEndpoint string = openai.properties.endpoint
output storageAccountName string = storage.name
