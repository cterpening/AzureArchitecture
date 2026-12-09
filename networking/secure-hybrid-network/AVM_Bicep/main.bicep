// Secure Hybrid Network - Bicep Implementation
// Source: https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz
// Note: This is a simplified template. For production use, consider creating separate module files.

targetScope = 'resourceGroup'

// Parameters
@description('Azure region for resources')
param location string = 'eastus'

@description('Environment name (dev, staging, prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Project name used in resource naming')
param projectName string = 'secure-hybrid'

@description('Tags to apply to all resources')
param tags object = {}

// Virtual Network Configuration
@description('Address space for the virtual network')
param vnetAddressSpace array = ['10.0.0.0/16']

@description('Address prefix for the Gateway subnet')
param gatewaySubnetPrefix string = '10.0.0.0/27'

@description('Address prefix for the Azure Firewall subnet')
param firewallSubnetPrefix string = '10.0.255.0/26'

@description('Address prefix for the DMZ subnet')
param dmzSubnetPrefix string = '10.0.1.0/24'

@description('Address prefix for the internal subnet')
param internalSubnetPrefix string = '10.0.2.0/24'

@description('Address prefix for the Azure Bastion subnet')
param bastionSubnetPrefix string = '10.0.3.0/26'

// VPN Gateway Configuration
@description('SKU for the VPN Gateway')
@allowed(['VpnGw1AZ', 'VpnGw2AZ', 'VpnGw3AZ'])
param vpnGatewaySku string = 'VpnGw1AZ'

@description('Generation of the VPN Gateway')
@allowed(['Generation1', 'Generation2'])
param vpnGatewayGeneration string = 'Generation1'

@description('Enable BGP for VPN Gateway')
param enableBgp bool = false

// On-Premises Configuration
@description('Public IP address of the on-premises VPN device')
param onPremisesGatewayIp string

@description('Address space of the on-premises network')
param onPremisesAddressSpace array = ['192.168.0.0/16']

@description('Shared key for VPN connection')
@secure()
param vpnSharedKey string

// Azure Firewall Configuration
@description('SKU tier for Azure Firewall')
@allowed(['Standard', 'Premium', 'Basic'])
param firewallSkuTier string = 'Standard'

@description('Threat intelligence mode for Azure Firewall')
@allowed(['Off', 'Alert', 'Deny'])
param firewallThreatIntelMode string = 'Alert'

// Azure Bastion Configuration
@description('Enable Azure Bastion deployment')
param enableBastion bool = true

// Monitoring Configuration
@description('Number of days to retain logs in Log Analytics')
@minValue(30)
@maxValue(730)
param logAnalyticsRetentionDays int = 30

// Variables
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var vnetName = 'vnet-${projectName}-${environment}'
var vpnGatewayName = 'vpngw-${projectName}-${environment}'
var vpnGatewayPipName = 'pip-vpngw-${projectName}-${environment}'
var localGatewayName = 'lgw-onprem-${environment}'
var vpnConnectionName = 'vpncon-${projectName}-${environment}'
var firewallName = 'afw-${projectName}-${environment}'
var firewallPipName = 'pip-afw-${projectName}-${environment}'
var bastionName = 'bas-${projectName}-${environment}'
var bastionPipName = 'pip-bas-${projectName}-${environment}'
var logAnalyticsName = 'log-${projectName}-${environment}'
var nsgDmzName = 'nsg-${projectName}-dmz-${environment}'
var nsgInternalName = 'nsg-${projectName}-internal-${environment}'

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  Project: projectName
})

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logAnalyticsRetentionDays
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
  }
}

// Virtual Network
resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: vnetAddressSpace
    }
    subnets: [
      {
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: gatewaySubnetPrefix
        }
      }
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: firewallSubnetPrefix
        }
      }
      {
        name: 'dmz-subnet'
        properties: {
          addressPrefix: dmzSubnetPrefix
          networkSecurityGroup: {
            id: nsgDmz.id
          }
        }
      }
      {
        name: 'internal-subnet'
        properties: {
          addressPrefix: internalSubnetPrefix
          networkSecurityGroup: {
            id: nsgInternal.id
          }
        }
      }
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: bastionSubnetPrefix
        }
      }
    ]
  }
}

// Network Security Groups
resource nsgDmz 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: nsgDmzName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowVPNInbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourceAddressPrefix: gatewaySubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: dmzSubnetPrefix
          destinationPortRange: '*'
        }
      }
      {
        name: 'AllowInternalOutbound'
        properties: {
          priority: 100
          direction: 'Outbound'
          access: 'Allow'
          protocol: '*'
          sourceAddressPrefix: dmzSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: internalSubnetPrefix
          destinationPortRange: '*'
        }
      }
    ]
  }
}

resource nsgInternal 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: nsgInternalName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowDMZInbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourceAddressPrefix: dmzSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: internalSubnetPrefix
          destinationPortRange: '*'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// VPN Gateway Public IP
resource vpnGatewayPip 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: vpnGatewayPipName
  location: location
  zones: ['1', '2', '3']
  tags: commonTags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

// VPN Gateway
// For fresh deployments, the gateway module names its nested IP configurations vNetGatewayConfig1 and vNetGatewayConfig2 in slot order. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. Public IPs, subnets and gateway SKUs are compared independently.
module vpnGatewayAvm 'br/public:avm/res/network/virtual-network-gateway:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, vpnGatewayName, 'vpnGateway')}'
  params: {
    skuName: vpnGatewaySku
    virtualNetworkResourceId: vnet.id
    existingPrimaryPublicIPResourceId: vpnGatewayPip.id
    clusterSettings: enableBgp
      ? {
          clusterMode: 'activePassiveBgp'
        }
      : {
          clusterMode: 'activePassiveNoBgp'
        }
    name: vpnGatewayName
    location: location
    tags: commonTags
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    vpnGatewayGeneration: vpnGatewayGeneration
    enableTelemetry: enableAvmTelemetry
  }
}

resource vpnGateway 'Microsoft.Network/virtualNetworkGateways@2023-05-01' existing = {
  name: vpnGatewayName
}

// Local Network Gateway (On-Premises)
resource localGateway 'Microsoft.Network/localNetworkGateways@2023-05-01' = {
  name: localGatewayName
  location: location
  tags: commonTags
  properties: {
    gatewayIpAddress: onPremisesGatewayIp
    localNetworkAddressSpace: {
      addressPrefixes: onPremisesAddressSpace
    }
  }
}

// VPN Connection
resource vpnConnection 'Microsoft.Network/connections@2023-05-01' = {
  name: vpnConnectionName
  location: location
  tags: commonTags
  properties: {
    connectionType: 'IPsec'
    virtualNetworkGateway1: {
      id: vpnGateway.id
      properties: {}
    }
    localNetworkGateway2: {
      id: localGateway.id
      properties: {}
    }
    sharedKey: vpnSharedKey
    enableBgp: enableBgp
  }
  dependsOn: [
    vpnGatewayAvm
  ]
}

// Azure Firewall Public IP
resource firewallPip 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: firewallPipName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

// Azure Firewall
resource firewall 'Microsoft.Network/azureFirewalls@2023-05-01' = {
  name: firewallName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: firewallSkuTier
    }
    threatIntelMode: firewallThreatIntelMode
    ipConfigurations: [
      {
        name: 'firewallConfig'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: firewallPip.id
          }
        }
      }
    ]
  }
}

// Azure Bastion Public IP
resource bastionPip 'Microsoft.Network/publicIPAddresses@2023-05-01' = if (enableBastion) {
  name: bastionPipName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

// Azure Bastion
resource bastion 'Microsoft.Network/bastionHosts@2023-05-01' = if (enableBastion) {
  name: bastionName
  location: location
  tags: commonTags
  sku: {
    name: 'Basic'
  }
  properties: {
    ipConfigurations: [
      {
        name: 'bastionConfig'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/AzureBastionSubnet'
          }
          publicIPAddress: {
            id: bastionPip.id
          }
        }
      }
    ]
  }
}

// Outputs
output vnetId string = vnet.id
output vnetName string = vnet.name
output vpnGatewayId string = vpnGateway.id
output vpnGatewayPublicIp string = vpnGatewayPip.properties.ipAddress
output firewallId string = firewall.id
output firewallPrivateIp string = firewall.properties.ipConfigurations[0].properties.privateIPAddress
output bastionId string = enableBastion ? bastion.id : ''
output logAnalyticsWorkspaceId string = logAnalytics.id
