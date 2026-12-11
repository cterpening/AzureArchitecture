param name string
param issuer string
param location string
param tags object

resource pricing 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: name
  location: location
  tags: tags
}
resource credential 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: pricing
  name: 'pricing'
  properties: {
    issuer: issuer
    subject: 'system:serviceaccount:refactor:pricing'
    audiences: [ 'api://AzureADTokenExchange' ]
  }
}
output clientId string = pricing.properties.clientId
output principalId string = pricing.properties.principalId
