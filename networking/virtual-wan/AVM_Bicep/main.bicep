param workload string = 'virtual-wan'
param location string = resourceGroup().location
param environment string = 'dev'
param enableMonitoring bool = true
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30
param owner string = 'platform-team@example.com'
param costCenter string = 'CC-000'
param dataClassification string = 'Internal'
param tags object = {}
param hubAddressPrefix string = '10.0.0.0/23'
param spoke1AddressSpace string = '10.1.0.0/16'
param spoke2AddressSpace string = '10.2.0.0/16'
param enableExpressRouteGateway bool = false

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(resourceGroup().id, workload, environment)
var prefix = '${workload}-${environment}-${suffix}'
var resourceTags = union(
  {
    Environment: environment
    Workload: workload
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: dataClassification
  },
  tags
)

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = if (enableMonitoring) {
  name: 'log-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = if (enableMonitoring) {
  name: 'id-${prefix}'
  location: location
  tags: resourceTags
}

// Virtual WAN uses branch-to-branch connectivity when the original omits this setting.
module wanAvm 'br/public:avm/res/network/virtual-wan:0.4.3' = {
  name: 'avm-${uniqueString(deployment().name, 'vwan-${prefix}', 'wan')}'
  params: {
    name: 'vwan-${prefix}'
    location: location
    tags: resourceTags
    type: 'Standard'
    enableTelemetry: enableAvmTelemetry
  }
}

resource wan 'Microsoft.Network/virtualWans@2024-05-01' existing = {
  name: 'vwan-${prefix}'
}

resource hub 'Microsoft.Network/virtualHubs@2024-05-01' = {
  name: 'vhub-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    addressPrefix: hubAddressPrefix
    virtualWan: { id: wan.id }
    sku: 'Standard'
  }
  dependsOn: [
    wanAvm
  ]
}

resource vpn 'Microsoft.Network/vpnGateways@2024-05-01' = {
  name: 'vpngw-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    virtualHub: { id: hub.id }
    vpnGatewayScaleUnit: 1
  }
}

resource expressRoute 'Microsoft.Network/expressRouteGateways@2024-05-01' = if (enableExpressRouteGateway) {
  name: 'ergw-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    virtualHub: { id: hub.id }
    autoScaleConfiguration: {
      bounds: { min: 1 }
    }
  }
}

var spokePrefixes = [spoke1AddressSpace, spoke2AddressSpace]
resource spokes 'Microsoft.Network/virtualNetworks@2024-05-01' = [
  for (cidr, i) in spokePrefixes: {
    name: 'vnet-spoke${i + 1}-${prefix}'
    location: location
    tags: resourceTags
    properties: {
      addressSpace: { addressPrefixes: [cidr] }
    }
  }
]

@batchSize(1)
resource connections 'Microsoft.Network/virtualHubs/hubVirtualNetworkConnections@2024-05-01' = [
  for (cidr, i) in spokePrefixes: {
    parent: hub
    name: 'conn-spoke${i + 1}'
    properties: {
      remoteVirtualNetwork: { id: spokes[i].id }
    }
  }
]

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: vpn
  name: 'diag-vpngw'
  properties: {
    workspaceId: workspace!.id
    logs: [
      for category in ['GatewayDiagnosticLog', 'IKEDiagnosticLog', 'RouteDiagnosticLog', 'TunnelDiagnosticLog']: {
        category: category
        enabled: true
      }
    ]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}

output virtualWanId string = wan.id
output virtualHubId string = hub.id
output vpnGatewayId string = vpn.id
output spoke1VnetId string = spokes[0].id
output spoke2VnetId string = spokes[1].id
output workspaceId string = enableMonitoring ? workspace!.id : ''
