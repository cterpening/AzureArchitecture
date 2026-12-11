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

type travelBackend = {
  legacyUrl: string
  legacyAudience: string
}

@description('Authenticated legacy SOAP booking endpoint for the optional versioned travel API.')
param travelBooking travelBackend?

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

module travelDeployment '../travel/deployment.json' = if (travelBooking != null) {
  name: 'travel-booking-v1'
  params: {
    apimName: apim.name
    config: travelBooking!
    apiDocument: loadJsonContent('../travel/api.json')
    policy: loadTextContent('../travel/policy.xml')
  }
}

output apimId string = apim.id
output gatewayUrl string = apim.properties.gatewayUrl
output developerPortalUrl string = apim.properties.developerPortalUrl
output principalId string = apim.identity.principalId
