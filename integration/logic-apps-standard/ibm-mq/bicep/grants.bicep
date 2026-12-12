param storageName string
param vaultName string
param secretName string
param principalId string

var writer = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
var secretsUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
resource account 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = { parent: account, name: 'default' }
resource inbox 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' existing = { parent: blobs, name: 'ibm-mq-receipts' }
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: vaultName }
resource secret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = { parent: vault, name: secretName }
resource dataGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: inbox
  name: guid(inbox.id, principalId, writer)
  properties: { principalId: principalId, roleDefinitionId: writer, principalType: 'ServicePrincipal' }
}
var sender = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'c6a89b2d-59bc-44d0-9896-0f6e12d7b80a')
resource queues 'Microsoft.Storage/storageAccounts/queueServices@2023-05-01' existing = { parent: account, name: 'default' }
resource notifications 'Microsoft.Storage/storageAccounts/queueServices/queues@2023-05-01' existing = { parent: queues, name: 'ibm-mq-ready' }
resource queueGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: notifications
  name: guid(notifications.id, principalId, sender)
  properties: { principalId: principalId, roleDefinitionId: sender, principalType: 'ServicePrincipal' }
}
resource keyGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: secret
  name: guid(secret.id, principalId, secretsUser)
  properties: { principalId: principalId, roleDefinitionId: secretsUser, principalType: 'ServicePrincipal' }
}
