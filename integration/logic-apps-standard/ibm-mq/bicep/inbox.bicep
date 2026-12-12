targetScope = 'resourceGroup'
param siteName string
param storageName string
param vaultName string
param passwordSecretName string

resource site 'Microsoft.Web/sites@2023-12-01' existing = { name: siteName }
resource account 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = { parent: account, name: 'default' }
resource inbox 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  name: 'ibm-mq-receipts'
  parent: blobs
  properties: { publicAccess: 'None' }
}
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: vaultName }
resource secret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = { name: passwordSecretName, parent: vault }
module grants 'grants.bicep' = {
  name: 'ibm-mq-inbox-access'
  params: { storageName: storageName, vaultName: vaultName, secretName: passwordSecretName, principalId: site.identity.principalId }
  dependsOn: [inbox]
}
output siteId string = site.id
output inboxUrl string = '${account.properties.primaryEndpoints.blob}${inbox.name}'
output passwordReference string = '@Microsoft.KeyVault(SecretUri=${vault.properties.vaultUri}secrets/${secret.name})'
