param workload string = 'er-vpn-coexist'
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
param vnetAddressSpace string = '10.0.0.0/16'
param gatewaySubnetPrefix string = '10.0.255.224/27'
param onpremAddressSpace string = '192.168.0.0/16'
@description('Public IPv4 address of the on-premises VPN device.')
param onpremGatewayIp string
@secure()
@minLength(1)
param sharedKey string
param enableExpressRoute bool = false

var suffix = uniqueString(resourceGroup().id, workload, environment)
var prefix = '${workload}-${environment}-${suffix}'
var resourceTags = union({
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}, tags)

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

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${prefix}'
  location: location
  tags: resourceTags
  properties: { addressSpace: { addressPrefixes: [vnetAddressSpace] } }
}
resource gatewaySubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: vnet
  name: 'GatewaySubnet'
  properties: { addressPrefix: gatewaySubnetPrefix }
}

resource vpnIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-vpngw-${prefix}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  zones: ['1', '2', '3']
  properties: { publicIPAllocationMethod: 'Static' }
}
resource vpn 'Microsoft.Network/virtualNetworkGateways@2024-05-01' = {
  name: 'vpngw-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    vpnGatewayGeneration: 'Generation2'
    sku: { name: 'VpnGw2AZ', tier: 'VpnGw2AZ' }
    ipConfigurations: [{
      name: 'vpn-gw-ipconfig'
      properties: {
        privateIPAllocationMethod: 'Dynamic'
        publicIPAddress: { id: vpnIp.id }
        subnet: { id: gatewaySubnet.id }
      }
    }]
  }
}

resource erIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = if (enableExpressRoute) {
  name: 'pip-ergw-${prefix}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  zones: ['1', '2', '3']
  properties: { publicIPAllocationMethod: 'Static' }
}
resource er 'Microsoft.Network/virtualNetworkGateways@2024-05-01' = if (enableExpressRoute) {
  name: 'ergw-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    gatewayType: 'ExpressRoute'
    sku: { name: 'ErGw1AZ', tier: 'ErGw1AZ' }
    ipConfigurations: [{
      name: 'er-gw-ipconfig'
      properties: {
        privateIPAllocationMethod: 'Dynamic'
        publicIPAddress: { id: erIp!.id }
        subnet: { id: gatewaySubnet.id }
      }
    }]
  }
  dependsOn: [vpn]
}

resource onprem 'Microsoft.Network/localNetworkGateways@2024-05-01' = {
  name: 'lng-onprem-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    gatewayIpAddress: onpremGatewayIp
    localNetworkAddressSpace: { addressPrefixes: [onpremAddressSpace] }
  }
}
resource tunnel 'Microsoft.Network/connections@2024-05-01' = {
  name: 'conn-vpn-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    connectionType: 'IPsec'
    // Network connections accept ID-only references to both existing gateways.
    #disable-next-line BCP035
    virtualNetworkGateway1: { id: vpn.id }
    #disable-next-line BCP035
    localNetworkGateway2: { id: onprem.id }
    sharedKey: sharedKey
  }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: vpn
  name: 'diag-vpngw'
  properties: {
    workspaceId: workspace!.id
    logs: [{ categoryGroup: 'allLogs', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}

output vnetId string = vnet.id
output vpnGatewayId string = vpn.id
output vpnPublicIp string = vpnIp.properties.ipAddress
output workspaceId string = enableMonitoring ? workspace!.id : ''
