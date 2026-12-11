param gatewayName string
param gatewayPrincipal string
param config object

resource gateway 'Microsoft.ApiManagement/service@2024-05-01' existing = { name: gatewayName }
var vaultParts = split(config.vaultId, '/')
module access 'bff-access.bicep' = {
  scope: resourceGroup(vaultParts[2], vaultParts[4])
  name: 'bff-secrets-access'
  params: { vaultName: last(vaultParts), gatewayPrincipal: gatewayPrincipal }
}
var values = {
  'bff-tenant': config.tenantId
  'bff-client': config.clientId
  'bff-scope': config.scope
  'bff-origin': config.publicOrigin
  'bff-upstream': config.upstreamUrl
}
resource named 'Microsoft.ApiManagement/service/namedValues@2024-05-01' = [for entry in items(values): {
  parent: gateway
  name: entry.key
  properties: { displayName: entry.key, value: entry.value, secret: false }
}]
var secretNames = { 'bff-client-secret': config.clientSecretName, 'bff-cookie-key': config.cookieKeyName }
resource secretValues 'Microsoft.ApiManagement/service/namedValues@2024-05-01' = [for entry in items(secretNames): {
  parent: gateway
  name: entry.key
  properties: {
    displayName: entry.key
    secret: true
    keyVault: { secretIdentifier: uri(config.vaultUrl, 'secrets/${entry.value}') }
  }
  dependsOn: [access]
}]
resource api 'Microsoft.ApiManagement/service/apis@2024-05-01' = {
  parent: gateway
  name: 'spa-bff'
  properties: {
    displayName: 'Browser session'
    path: 'bff'
    apiRevision: '1'
    protocols: ['https']
    subscriptionRequired: false
    format: 'openapi+json'
    value: loadTextContent('../bff/openapi.json')
  }
}
var operations = [
  { id: 'app', policy: loadTextContent('../bff/policies/app.xml') }
  { id: 'script', policy: loadTextContent('../bff/policies/script.xml') }
  { id: 'login', policy: loadTextContent('../bff/policies/login.xml') }
  { id: 'callback', policy: loadTextContent('../bff/policies/callback.xml') }
  { id: 'profile', policy: loadTextContent('../bff/policies/profile.xml') }
  { id: 'logout', policy: loadTextContent('../bff/policies/logout.xml') }
]
resource policies 'Microsoft.ApiManagement/service/apis/operations/policies@2024-05-01' = [for op in operations: {
  name: '${gatewayName}/spa-bff/${op.id}/policy'
  properties: { format: 'rawxml', value: op.policy }
  dependsOn: [api, named, secretValues]
}]
