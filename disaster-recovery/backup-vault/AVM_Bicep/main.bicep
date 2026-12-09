@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ops-team@example.com'
@description('Cost center')
param costCenter string = 'CC-OPS-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'backupvault'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module backupVaultAvm 'br/public:avm/res/data-protection/backup-vault:0.13.4' = {
  name: 'avm-${uniqueString(deployment().name, 'bvault-${environment}', 'backupVault')}'
  params: {
    dataStoreType: 'VaultStore'
    type: 'GeoRedundant'
    infrastructureEncryption: 'Disabled'
    name: 'bvault-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource backupVault 'Microsoft.DataProtection/backupVaults@2023-05-01' existing = {
  name: 'bvault-${environment}'
}

output backupVaultId string = backupVault.id
output backupVaultPrincipalId string = backupVault.identity.principalId
