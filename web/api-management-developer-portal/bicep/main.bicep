@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Publisher email')
param publisherEmail string = 'api-team@example.com'
@description('Owner')
param owner string = 'api-team@example.com'
@description('Cost center')
param costCenter string = 'CC-API-001'

var tags = {
  Environment: environment
  Workload: 'apim-portal'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource apim 'Microsoft.ApiManagement/service@2023-03-01-preview' = {
  name: 'apim-portal-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Developer'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publisherName: 'Contoso API Team'
    publisherEmail: publisherEmail
  }
}

output apimId string = apim.id
output gatewayUrl string = apim.properties.gatewayUrl
output developerPortalUrl string = apim.properties.developerPortalUrl
output principalId string = apim.identity.principalId
