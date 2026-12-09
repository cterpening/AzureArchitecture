@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'compute-team@example.com'
@description('Cost center')
param costCenter string = 'CC-COMPUTE-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var storageAccountName = 'stbatch${environment}${take(uniqueString(resourceGroup().id), 6)}'

var tags = {
  Environment: environment
  Workload: 'batch'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
  }
}

module batchAccountAvm 'br/public:avm/res/batch/batch-account:0.12.1' = {
  name: 'avm-${uniqueString(deployment().name, 'batch${environment}', 'batchAccount')}'
  params: {
    storageAccountResourceId: storage.id
    storageAuthenticationMode: 'StorageKeys'
    name: 'batch${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    poolAllocationMode: 'BatchService'
    enableTelemetry: enableAvmTelemetry
  }
}

resource batchAccount 'Microsoft.Batch/batchAccounts@2023-05-01' existing = {
  name: 'batch${environment}'
}

output batchAccountId string = batchAccount.id
output batchAccountEndpoint string = batchAccount.properties.accountEndpoint
output batchPrincipalId string = batchAccount.identity.principalId
