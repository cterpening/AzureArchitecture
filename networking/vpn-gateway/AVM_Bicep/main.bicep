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
  Workload: 'vpngw'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-vpngw-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: '10.0.255.0/27'
        }
      }
    ]
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: 'pip-vpngw-${environment}'
  location: location
  zones: ['1', '2', '3']
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// For fresh deployments, the gateway module names its nested IP configurations vNetGatewayConfig1 and vNetGatewayConfig2 in slot order. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. Public IPs, subnets and gateway SKUs are compared independently.
module vpnGatewayAvm 'br/public:avm/res/network/virtual-network-gateway:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, 'vpngw-${environment}', 'vpnGateway')}'
  params: {
    skuName: 'VpnGw1AZ'
    virtualNetworkResourceId: vnet.id
    existingPrimaryPublicIPResourceId: pip.id
    clusterSettings: {
      clusterMode: 'activePassiveNoBgp'
    }
    name: 'vpngw-${environment}'
    location: location
    tags: tags
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    enableTelemetry: enableAvmTelemetry
  }
}

resource vpnGateway 'Microsoft.Network/virtualNetworkGateways@2023-04-01' existing = {
  name: 'vpngw-${environment}'
}

output vpnGatewayId string = vpnGateway.id
output gatewayPublicIp string = pip.properties.ipAddress
