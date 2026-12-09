param location string = 'eastus2'
@description('Region for the regional Standard model deployment.')
param openaiLocation string = 'eastus'
@minLength(1)
@maxLength(12)
param projectName string = 'docintel'
param environment string = 'dev'
param owner string = 'platform-team@example.com'
param costCenter string = 'CC-000'
param tags object = {}

@description('Enable only after confirming model availability and regional Standard quota.')
param deployModel bool = false
param modelName string = 'gpt-4o'
param modelVersion string = '2024-11-20'
@minValue(1)
param modelCapacity int = 30

@description('Optional object ID to receive Key Vault Secrets Officer on this vault.')
param vaultOfficerObjectId string = ''
@allowed(['User', 'Group', 'ServicePrincipal'])
param vaultOfficerType string = 'User'
param enableMonitoring bool = true
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(resourceGroup().id, projectName, environment)
var resourceTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Confidential'
  },
  tags
)

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stdoc${suffix}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
}
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [
  for containerName in ['documents', 'results']: {
    parent: blobService
    name: containerName
    properties: { publicAccess: 'None' }
  }
]

var aiAccounts = [
  { name: 'docintel-${suffix}', kind: 'FormRecognizer', region: location }
  { name: 'openai-${suffix}', kind: 'OpenAI', region: openaiLocation }
]
module accountsAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = [
  for account in aiAccounts: {
    name: 'avm-${uniqueString(deployment().name, account.name, 'accounts')}'
    params: {
      disableLocalAuth: false
      restrictOutboundNetworkAccess: false
      publicNetworkAccess: 'Enabled'
      name: account.name
      location: account.region
      tags: resourceTags
      kind: account.kind
      managedIdentities: {
        systemAssigned: true
      }
      sku: 'S0'
      customSubDomainName: account.name
      enableTelemetry: enableAvmTelemetry
    }
  }
]

resource accounts 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = [
  for account in aiAccounts: {
    name: account.name
  }
]
resource model 'Microsoft.CognitiveServices/accounts/deployments@2024-10-01' = if (deployModel) {
  parent: accounts[1]
  name: modelName
  sku: { name: 'Standard', capacity: modelCapacity }
  properties: {
    model: { format: 'OpenAI', name: modelName, version: modelVersion }
  }
  dependsOn: [
    accountsAvm
  ]
}

resource search 'Microsoft.Search/searchServices@2023-11-01' = {
  name: 'srch-${suffix}'
  location: location
  sku: { name: 'standard' }
  identity: { type: 'SystemAssigned' }
  tags: resourceTags
  properties: { replicaCount: 1, partitionCount: 1 }
}
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-doc-${suffix}'
  location: location
  tags: resourceTags
  properties: {
    tenantId: tenant().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    enablePurgeProtection: true
    accessPolicies: []
  }
}

var readerRole = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
)
resource searchStorageReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, search.id, readerRole)
  scope: storage
  properties: {
    principalId: search.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: readerRole
  }
}
resource documentStorageReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, accounts[0].id, readerRole)
  scope: storage
  properties: {
    principalId: accounts[0].identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: readerRole
  }
  dependsOn: [
    accountsAvm
  ]
}
var officerRole = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  'b86a8fe4-44ce-4948-aee5-eccb2c155cd7'
)
resource vaultOfficer 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(vaultOfficerObjectId)) {
  scope: vault
  name: guid(vault.id, vaultOfficerObjectId, officerRole)
  properties: { principalId: vaultOfficerObjectId, principalType: vaultOfficerType, roleDefinitionId: officerRole }
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: 'log-doc-${suffix}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: logRetentionDays }
}
var exportLogs = [{ categoryGroup: 'allLogs', enabled: true }]
var exportMetrics = [{ category: 'AllMetrics', enabled: true }]
resource accountDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [
  for (account, index) in aiAccounts: if (enableMonitoring) {
    scope: accounts[index]
    name: 'diag-${account.kind}'
    properties: { workspaceId: workspace!.id, logs: exportLogs, metrics: exportMetrics }
    dependsOn: [
      accountsAvm
    ]
  }
]
resource searchDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: search
  name: 'diag-search'
  properties: { workspaceId: workspace!.id, logs: exportLogs, metrics: exportMetrics }
}

output storageAccountName string = storage.name
output documentIntelligenceEndpoint string = accounts[0].properties.endpoint
output openaiEndpoint string = accounts[1].properties.endpoint
output searchServiceName string = search.name
output vaultUri string = vault.properties.vaultUri

@description('Optional Office 365 connector, approved sender, analysis model and intake activation flag.')
param pdfMail object?

module forms '../bicep/mail-forms.bicep' = if (pdfMail != null) {
  name: 'pdf-mail-forms'
  params: {
    prefix: 'forms${suffix}'
    location: location
    tags: resourceTags
    analysisAccount: accounts[0].name
    settings: pdfMail!
  }
  dependsOn: [accounts[0], accountsAvm]
}
output formsFunctionName string? = pdfMail == null ? null : forms!.outputs.functionName
