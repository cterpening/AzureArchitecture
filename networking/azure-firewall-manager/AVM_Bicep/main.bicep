@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'network-team@example.com'
@description('Cost center')
param costCenter string = 'CC-NET-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'fwmgr'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-fwmgr-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

// Firewall threat intelligence defaults to Alert with an empty allowlist. For enabled Firewall Insights the module uses 365-day retention unless the starter specifies another value.
module firewallPolicyAvm 'br/public:avm/res/network/firewall-policy:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, 'fwpol-${environment}', 'firewallPolicy')}'
  params: {
    threatIntelMode: 'Alert'
    tier: 'Premium'
    insightsIsEnabled: true
    defaultWorkspaceResourceId: logWorkspace.id
    name: 'fwpol-${environment}'
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource firewallPolicy 'Microsoft.Network/firewallPolicies@2023-04-01' existing = {
  name: 'fwpol-${environment}'
}

output firewallPolicyId string = firewallPolicy.id
output logWorkspaceId string = logWorkspace.id
