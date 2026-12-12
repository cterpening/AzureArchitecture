param name string
param location string = resourceGroup().location
@description('Exact HTTPS OIDC issuer returned by the private AKS cluster.')
param issuer string
resource app 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: name
  location: location
}
resource access 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: app
  name: 'terminal'
  properties: {
    audiences: ['api://AzureADTokenExchange']
    issuer: startsWith(issuer, 'https://') && !contains(issuer, ' ') ? issuer : fail('Expected an HTTPS AKS issuer.')
    subject: 'system:serviceaccount:zos-pilot:terminal'
  }
}
output clientId string = app.properties.clientId
output principalId string = app.properties.principalId
