@description('Azure region for stamps')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'deploy-stamp'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
@description('Number of stamps (1-based index used for naming)')
param stampCount int = 2

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var tmName = 'tm-${workload}-${environment}'
var lawName = 'law-${workload}-${environment}'

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource tm 'Microsoft.Network/trafficManagerProfiles@2022-04-01' = {
  name: tmName
  location: 'global'
  tags: tags
  properties: {
    trafficRoutingMethod: 'Weighted'
    dnsConfig: {
      relativeName: '${workload}-${environment}'
      ttl: 30
    }
    monitorConfig: {
      protocol: 'HTTPS'
      port: 443
      path: '/health'
      intervalInSeconds: 30
      timeoutInSeconds: 10
      toleratedNumberOfFailures: 3
    }
  }
}

resource diagTm 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-tm'
  scope: tm
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'ProbeHealthStatusEvents'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

// Stamp loop — App Service Plan + Web App per stamp
resource asp 'Microsoft.Web/serverfarms@2023-01-01' = [
  for i in range(0, stampCount): {
    name: 'asp-${workload}-stamp${padLeft(i + 1, 2, '0')}-${environment}'
    location: location
    tags: union(tags, { StampIndex: string(i + 1) })
    kind: 'linux'
    sku: {
      name: 'P1v3'
      tier: 'PremiumV3'
    }
    properties: {
      reserved: true
    }
  }
]

// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module appAvm 'br/public:avm/res/web/site:0.24.1' = [
  for i in range(0, stampCount): {
    name: 'avm-${uniqueString(deployment().name, 'app-${workload}-stamp${padLeft(i + 1, 2, '0')}-${environment}', 'app')}'
    params: {
      serverFarmResourceId: asp[i].id
      kind: 'app,linux'
      clientAffinityProxyEnabled: false
      clientCertMode: 'Required'
      name: 'app-${workload}-stamp${padLeft(i + 1, 2, '0')}-${environment}'
      location: location
      tags: union(tags, { StampIndex: string(i + 1) })
      managedIdentities: {
        systemAssigned: true
      }
      siteConfig: {
        linuxFxVersion: 'DOTNETCORE|10.0'
      }
      httpsOnly: true
      enableTelemetry: enableAvmTelemetry
    }
  }
]

output tmFqdn string = tm.properties.dnsConfig.fqdn
