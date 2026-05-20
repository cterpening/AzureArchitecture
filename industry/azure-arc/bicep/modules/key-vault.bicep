targetScope = 'resourceGroup'

param namePrefix string
param location string
param keyVaultSku string
param environment string
param tags object

var purgeProtection = environment == 'prod'

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: 'kv-${namePrefix}'
  location: location
  tags: tags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: keyVaultSku
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enablePurgeProtection: purgeProtection ? true : null
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

output keyVaultId string = keyVault.id
output keyVaultUri string = keyVault.properties.vaultUri
output keyVaultName string = keyVault.name
