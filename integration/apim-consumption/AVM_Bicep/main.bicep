@description('Azure region for all resources.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'apim'

@description('Owner tag value.')
param owner string = 'api-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('API Management publisher name.')
param publisherName string = 'My Organization'

@description('API Management publisher email.')
param publisherEmail string = 'apiteam@example.com'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var apimName = 'apim-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

// The module sets the minimum management API version to 2021-08-01 unless configured otherwise. It retains the developer portal on supported SKUs, the original gateway networking, and Azure's service-managed TLS cipher configuration.
module apimAvm 'br/public:avm/res/api-management/service:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, apimName, 'apim')}'
  params: {
    skuCapacity: 0
    enableDeveloperPortal: true
    customProperties: {}
    name: apimName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    sku: 'Consumption'
    publisherName: publisherName
    publisherEmail: publisherEmail
    enableTelemetry: enableAvmTelemetry
  }
}

resource apim 'Microsoft.ApiManagement/service@2023-03-01-preview' existing = {
  name: apimName
}

resource echoApi 'Microsoft.ApiManagement/service/apis@2023-03-01-preview' = {
  parent: apim
  name: 'echo-api'
  properties: {
    displayName: 'Echo API'
    path: 'echo'
    protocols: [
      'https'
    ]
    serviceUrl: 'https://httpbin.org'
    subscriptionRequired: true
    format: 'openapi'
    value: '{"openapi":"3.0.1","info":{"title":"Echo API","version":"1.0"},"paths":{"/get":{"get":{"summary":"Echo GET","operationId":"echo-get","responses":{"200":{"description":"Success"}}}}}}'
  }
  dependsOn: [
    apimAvm
  ]
}

resource echoApiPolicy 'Microsoft.ApiManagement/service/apis/policies@2023-03-01-preview' = {
  parent: echoApi
  name: 'policy'
  properties: {
    format: 'xml'
    value: '<policies><inbound><base /><rate-limit-by-key calls="100" renewal-period="60" counter-key="@(context.Subscription?.Key ?? context.Request.IpAddress)" /></inbound><backend><base /></backend><outbound><base /></outbound><on-error><base /></on-error></policies>'
  }
}

output gatewayUrl string = apim.properties.gatewayUrl
output developerPortalUrl string = apim.properties.developerPortalUrl
output apimName string = apim.name
output systemIdentityPrincipalId string = apim.identity.principalId
