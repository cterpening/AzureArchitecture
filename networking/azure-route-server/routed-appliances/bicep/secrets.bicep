param vaultName string
param identityId string
param principalId string
param secretNames string[]

resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: vaultName }
resource secrets 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = [for name in secretNames: {
  parent: vault
  name: name
}]
var role = subscriptionResourceId('Microsoft.Authorization/roleDefinitions','4633458b-17de-408a-b874-0445c86b69e6')
resource grants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (secret,i) in secretNames: {
  name: guid(secrets[i].id,identityId,role)
  scope: secrets[i]
  properties: { roleDefinitionId: role, principalId: principalId, principalType: 'ServicePrincipal' }
}]
