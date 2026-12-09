@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'web-team@example.com'
@description('Cost center')
param costCenter string = 'CC-WEB-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'static-web-api'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'public'
}

module swaAvm 'br/public:avm/res/web/static-site:0.9.6' = {
  name: 'avm-${uniqueString(deployment().name, 'swa-api-${environment}', 'swa')}'
  params: {
    name: 'swa-api-${environment}'
    location: location
    tags: tags
    sku: 'Standard'
    enableTelemetry: enableAvmTelemetry
  }
}

resource swa 'Microsoft.Web/staticSites@2022-09-01' existing = {
  name: 'swa-api-${environment}'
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
