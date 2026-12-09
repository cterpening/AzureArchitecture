@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ai-team@example.com'
@description('Cost center')
param costCenter string = 'CC-AI-003'
@description('Tenant ID')
param tenantId string = '00000000-0000-0000-0000-000000000000'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'ml-studio'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'stoaml${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: 'kv-aml-${environment}'
  location: location
  tags: tags
  properties: {
    tenantId: tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    enableRbacAuthorization: true
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-aml-${environment}'
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
  }
}

module mlWorkspaceAvm 'br/public:avm/res/machine-learning-services/workspace:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, 'aml-${environment}', 'mlWorkspace')}'
  params: {
    associatedStorageAccountResourceId: storageAccount.id
    associatedKeyVaultResourceId: keyVault.id
    associatedApplicationInsightsResourceId: appInsights.id
    sku: 'Basic'
    publicNetworkAccess: 'Enabled'
    name: 'aml-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource mlWorkspace 'Microsoft.MachineLearningServices/workspaces@2023-04-01' existing = {
  name: 'aml-${environment}'
}

output workspaceId string = mlWorkspace.id
