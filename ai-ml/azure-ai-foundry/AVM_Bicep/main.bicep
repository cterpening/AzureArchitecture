@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'ai-foundry'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var storageName = 'staifoundry${environment}'
var kvName = 'kv-ai-foundry-${environment}'
var appiName = 'appi-ai-foundry-${environment}'
var hubName = 'mlw-hub-${workload}-${environment}'
var projectName = 'mlw-proj-${workload}-${environment}'

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: kvName
  location: location
  tags: tags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enabledForDeployment: false
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appiName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
  }
}

module aiHubAvm 'br/public:avm/res/machine-learning-services/workspace:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, hubName, 'aiHub')}'
  params: {
    associatedStorageAccountResourceId: storage.id
    associatedKeyVaultResourceId: keyVault.id
    associatedApplicationInsightsResourceId: appInsights.id
    sku: 'Basic'
    publicNetworkAccess: 'Enabled'
    name: hubName
    location: location
    tags: tags
    kind: 'Hub'
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource aiHub 'Microsoft.MachineLearningServices/workspaces@2024-01-01-preview' existing = {
  name: hubName
}

module aiProjectAvm 'br/public:avm/res/machine-learning-services/workspace:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, projectName, 'aiProject')}'
  params: {
    sku: 'Basic'
    publicNetworkAccess: 'Enabled'
    name: projectName
    location: location
    tags: tags
    kind: 'Project'
    managedIdentities: {
      systemAssigned: true
    }
    hubResourceId: aiHub.id
    enableTelemetry: enableAvmTelemetry
  }
  dependsOn: [
    aiHubAvm
  ]
}
