param vaultName string
param principalId string
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: vaultName }
var names = ['wordpress-db-password', 'wordpress-admin-password']
resource secrets 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = [for name in names: {
  parent: vault
  name: name
}]
var secretsUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
resource grants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (name, i) in names: {
  name: guid(vault.id, name, principalId, secretsUser)
  scope: secrets[i]
  properties: { roleDefinitionId: secretsUser, principalId: principalId, principalType: 'ServicePrincipal' }
}]
