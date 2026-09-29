// Azure Managed Identity Federation (Workload Identity)
// Pattern #159 — security/managed-identity-federation

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'midfed'

@description('Owner tag.')
param owner string = 'platform-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('OIDC issuer URL from AKS cluster.')
param aksOidcIssuerUrl string = 'https://placeholder.oidc.eastus2.azmk8s.io'

@description('Kubernetes service account name.')
param serviceAccountName string = 'workload-sa'

@description('Kubernetes namespace.')
param serviceAccountNamespace string = 'default'

var identityName = 'id-${workload}-${environment}'
var fedCredName = 'fed-aks-${serviceAccountNamespace}-${serviceAccountName}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: tags
}

resource federatedCredential 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: identity
  name: fedCredName
  properties: {
    audiences: ['api://AzureADTokenExchange']
    issuer: aksOidcIssuerUrl
    subject: 'system:serviceaccount:${serviceAccountNamespace}:${serviceAccountName}'
  }
}

output identityClientId string = identity.properties.clientId
output identityPrincipalId string = identity.properties.principalId
output federatedCredentialId string = federatedCredential.id
