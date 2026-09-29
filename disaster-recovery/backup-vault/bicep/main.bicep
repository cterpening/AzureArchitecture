@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ops-team@example.com'
@description('Cost center')
param costCenter string = 'CC-OPS-001'

var tags = {
  Environment: environment
  Workload: 'backupvault'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource backupVault 'Microsoft.DataProtection/backupVaults@2023-05-01' = {
  name: 'bvault-${environment}'
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    storageSettings: [
      {
        datastoreType: 'VaultStore'
        type: 'GeoRedundant'
      }
    ]
  }
}

output backupVaultId string = backupVault.id
output backupVaultPrincipalId string = backupVault.identity.principalId
