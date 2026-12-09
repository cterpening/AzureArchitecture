@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'storage-team@example.com'
@description('Cost center')
param costCenter string = 'CC-STG-002'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'secure-storage'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

module storageAccountAvm 'br/public:avm/res/storage/storage-account:0.33.4' = {
  name: 'avm-${uniqueString(deployment().name, 'stsecure${environment}', 'storageAccount')}'
  params: {
    blobServices: {}
    requireInfrastructureEncryption: false
    allowBlobPublicAccess: false
    isLocalUserEnabled: true
    name: 'stsecure${environment}'
    location: location
    tags: tags
    kind: 'StorageV2'
    managedIdentities: {
      systemAssigned: true
    }
    skuName: 'Standard_GRS'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowSharedKeyAccess: false
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' existing = {
  name: 'stsecure${environment}'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-storage-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

output storageAccountId string = storageAccount.id
