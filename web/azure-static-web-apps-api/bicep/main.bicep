@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'web-team@example.com'
@description('Cost center')
param costCenter string = 'CC-WEB-001'

var tags = {
  Environment: environment
  Workload: 'static-web-api'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'public'
}

resource swa 'Microsoft.Web/staticSites@2022-09-01' = {
  name: 'swa-api-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
  }
  properties: {}
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-swa-${environment}'
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
  }
}

output swaHostname string = swa.properties.defaultHostname
