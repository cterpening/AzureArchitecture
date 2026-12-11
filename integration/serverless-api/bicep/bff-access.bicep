param vaultName string
param gatewayPrincipal string
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: vaultName }
var role = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
resource secrets 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(vault.id, gatewayPrincipal, role)
  scope: vault
  properties: { roleDefinitionId: role, principalId: gatewayPrincipal, principalType: 'ServicePrincipal' }
}
