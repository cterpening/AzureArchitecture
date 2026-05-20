param location string
param projectName string
param environment string
param suffix string
param subnetAppId string
param subnetDbId string
param subnetMgmtId string
param tags object

var keyVaultName = 'kv-${projectName}-${environment}-${suffix}'

resource kv 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
      virtualNetworkRules: [
        { id: subnetAppId }
        { id: subnetDbId }
        { id: subnetMgmtId }
      ]
    }
  }
}

output keyVaultId string = kv.id
output keyVaultUri string = kv.properties.vaultUri
