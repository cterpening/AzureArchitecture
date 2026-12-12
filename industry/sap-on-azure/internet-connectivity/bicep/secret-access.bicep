param vault string
param secret string
param principalId string
resource kv 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: vault }
resource cert 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = { parent: kv, name: secret }
var role = subscriptionResourceId('Microsoft.Authorization/roleDefinitions','4633458b-17de-408a-b874-0445c86b69e6')
resource assignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: cert
  name: guid(cert.id, principalId, role)
  properties: {
    principalId: principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: role
  }
}
