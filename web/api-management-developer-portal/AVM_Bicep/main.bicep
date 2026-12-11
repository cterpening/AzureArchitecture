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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

// The module sets the minimum management API version to 2021-08-01 unless configured otherwise. It retains the developer portal on supported SKUs, the original gateway networking, and Azure’s service-managed TLS cipher configuration.
module apimAvm 'br/public:avm/res/api-management/service:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, 'apim-portal-${environment}', 'apim')}'
  params: {
    skuCapacity: 1
    enableDeveloperPortal: true
    customProperties: {}
    name: 'apim-portal-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    sku: 'Developer'
    publisherName: 'Contoso API Team'
    publisherEmail: publisherEmail
    enableTelemetry: enableAvmTelemetry
  }
}

resource apim 'Microsoft.ApiManagement/service@2023-03-01-preview' existing = {
  name: 'apim-portal-${environment}'
}

module travelDeployment '../travel/deployment.json' = if (travelBooking != null) {
  name: 'travel-booking-v1'
  params: {
    apimName: apim.name
    config: travelBooking!
    apiDocument: loadJsonContent('../travel/api.json')
    policy: loadTextContent('../travel/policy.xml')
  }
  dependsOn: [apimAvm]
}

output apimId string = apim.id
output gatewayUrl string = apim.properties.gatewayUrl
output developerPortalUrl string = apim.properties.developerPortalUrl
output principalId string = apim.identity.principalId
