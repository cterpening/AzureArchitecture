@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Hub VNet CIDR')
param hubCidr string = '10.0.0.0/22'

@description('GatewaySubnet CIDR (/27 minimum)')
param gatewaySubnetCidr string = '10.0.0.0/27'

@description('ExpressRoute gateway SKU')
@allowed(['Standard', 'HighPerformance', 'UltraPerformance', 'ErGw1AZ', 'ErGw2AZ', 'ErGw3AZ'])
param erGatewaySku string = 'Standard'

@description('VPN gateway SKU')
@allowed(['VpnGw1', 'VpnGw2', 'VpnGw3', 'VpnGw1AZ', 'VpnGw2AZ', 'VpnGw3AZ'])
param vpnGatewaySku string = 'VpnGw1'

@description('BGP ASN for VPN gateway')
param vpnBgpAsn int = 65515

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var hubVnetName = 'vnet-${projectName}-hub-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: hubVnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: { addressPrefixes: [hubCidr] }
    subnets: [
      {
        name: 'GatewaySubnet'
        properties: { addressPrefix: gatewaySubnetCidr }
      }
    ]
  }
}

var gatewaySubnetId = '${hubVnet.id}/subnets/GatewaySubnet'

resource erGwPip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: 'pip-ergw-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource vpnGwPip1 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: 'pip-vpngw-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource vpnGwPip2 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: 'pip-vpngw-aa-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource erGateway 'Microsoft.Network/virtualNetworkGateways@2023-04-01' = {
  name: 'ergw-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    gatewayType: 'ExpressRoute'
    sku: {
      name: erGatewaySku
      tier: erGatewaySku
    }
    ipConfigurations: [
      {
        name: 'erGwIpConfig'
        properties: {
          publicIPAddress: { id: erGwPip.id }
          subnet: { id: gatewaySubnetId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}

resource vpnGateway 'Microsoft.Network/virtualNetworkGateways@2023-04-01' = {
  name: 'vpngw-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    sku: {
      name: vpnGatewaySku
      tier: vpnGatewaySku
    }
    activeActive: true
    enableBgp: true
    bgpSettings: {
      asn: vpnBgpAsn
    }
    ipConfigurations: [
      {
        name: 'vpnGwIpConfig'
        properties: {
          publicIPAddress: { id: vpnGwPip1.id }
          subnet: { id: gatewaySubnetId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
      {
        name: 'vpnGwIpConfigAA'
        properties: {
          publicIPAddress: { id: vpnGwPip2.id }
          subnet: { id: gatewaySubnetId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}

output hubVnetId string = hubVnet.id
output expressRouteGatewayId string = erGateway.id
output vpnGatewayId string = vpnGateway.id
output vpnPublicIp1 string = vpnGwPip1.properties.ipAddress
output vpnPublicIp2 string = vpnGwPip2.properties.ipAddress
output logAnalyticsWorkspaceId string = logAnalytics.id
