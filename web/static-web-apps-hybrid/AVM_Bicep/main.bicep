// Azure Static Web Apps — Hybrid Rendering (SSR + Static)
// Pattern #142 — web/static-web-apps-hybrid

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'swa'

@description('Owner tag.')
param owner string = 'web-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('SKU tier: Free or Standard.')
param skuTier string = 'Standard'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var swaName = 'stapp-${workload}-${environment}'
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

module swaAvm 'br/public:avm/res/web/static-site:0.9.6' = {
  name: 'avm-${uniqueString(deployment().name, swaName, 'swa')}'
  params: {
    name: swaName
    location: location
    tags: tags
    sku: skuTier
    stagingEnvironmentPolicy: 'Enabled'
    allowConfigFileUpdates: true
    enterpriseGradeCdnStatus: 'Disabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource swa 'Microsoft.Web/staticSites@2022-09-01' existing = {
  name: swaName
}

output swaDefaultHostname string = swa.properties.defaultHostname
output swaId string = swa.id
