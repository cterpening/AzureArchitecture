@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'storage-team@example.com'
@description('Cost center')
param costCenter string = 'CC-STG-003'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'backup-blobs'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'stbackupblob${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

module backupVaultAvm 'br/public:avm/res/data-protection/backup-vault:0.13.4' = {
  name: 'avm-${uniqueString(deployment().name, 'bvault-blobs-${environment}', 'backupVault')}'
  params: {
    dataStoreType: 'VaultStore'
    type: 'LocallyRedundant'
    infrastructureEncryption: 'Disabled'
    name: 'bvault-blobs-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource backupVault 'Microsoft.DataProtection/backupVaults@2023-05-01' existing = {
  name: 'bvault-blobs-${environment}'
}

output backupVaultId string = backupVault.id
