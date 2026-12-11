@description('Name of the hub virtual network')
param hubVnetName string = 'vnet-hub-prod'

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Address space for the hub virtual network')
param hubAddressSpace string = '10.0.0.0/16'

@description('Address prefix for GatewaySubnet')
param gatewaySubnetPrefix string = '10.0.0.0/24'

@description('Address prefix for AzureFirewallSubnet')
param azureFirewallSubnetPrefix string = '10.0.1.0/24'

@description('Address prefix for AzureBastionSubnet')
param azureBastionSubnetPrefix string = '10.0.2.0/24'

@description('Address prefix for shared services subnet')
param sharedServicesSubnetPrefix string = '10.0.10.0/24'

@description('Deploy Azure Firewall in the hub')
param enableFirewall bool = true

@description('Optional object with source and destination spoke names and mode direct or firewall.')
param spokeConnection object = {}

var spokeNames = map(spokes, s => s.name)
var spokeByName = toObject(spokes, s => s.name)
var knownPair = contains(spokeNames, spokeConnection.?source) && contains(spokeNames, spokeConnection.?destination) && spokeConnection.?source != spokeConnection.?destination
var validMode = spokeConnection.?mode == 'direct' || (spokeConnection.?mode == 'firewall' && enableFirewall)
var connectionMode = empty(spokeConnection) ? 'none' : (knownPair && validMode ? string(spokeConnection.mode) : fail('Select two distinct existing spokes and mode direct or firewall. Firewall mode requires enableFirewall.'))
var peers = connectionMode == 'none' ? {} : {
  '${spokeConnection.source}': spokeByName[spokeConnection.destination]
  '${spokeConnection.destination}': spokeByName[spokeConnection.source]
}

@description('Azure Firewall name')
param firewallName string = 'afw-hub-prod'

@description('Azure Firewall SKU tier')
@allowed([
  'Standard'
  'Premium'
])
param firewallSkuTier string = 'Standard'

@description('Availability zones for Azure Firewall and public IP')
param firewallZones array = [
  '1'
  '2'
  '3'
]

@description('Allow the hub peering to advertise gateway transit')
param enableGatewayTransit bool = false

@description('Allow spokes to use remote gateways from the hub')
param allowGatewayTransitToSpokes bool = false

@description('Apply a CanNotDelete resource group lock')
param enableResourceLock bool = false

@description('Spoke network definitions')
param spokes array = [
  {
    name: 'app1'
    vnetName: 'vnet-spoke-app1-prod'
    addressSpace: '10.1.0.0/16'
    subnetName: 'workload'
    subnetPrefix: '10.1.1.0/24'
    tags: {
      Workload: 'App1'
      Tier: 'Application'
    }
  }
  {
    name: 'app2'
    vnetName: 'vnet-spoke-app2-prod'
    addressSpace: '10.2.0.0/16'
    subnetName: 'workload'
    subnetPrefix: '10.2.1.0/24'
    tags: {
      Workload: 'App2'
      Tier: 'Data'
    }
  }
]

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Production'
  ManagedBy: 'Bicep'
  Pattern: 'Hub-Spoke-Topology'
  CostCenter: 'Networking'
  Owner: 'Platform-Team'
}

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: hubVnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        hubAddressSpace
      ]
    }
    subnets: concat(
      [
        {
          name: 'GatewaySubnet'
          properties: {
            addressPrefix: gatewaySubnetPrefix
          }
        }
        {
          name: 'AzureBastionSubnet'
          properties: {
            addressPrefix: azureBastionSubnetPrefix
          }
        }
        {
          name: 'shared-services'
          properties: {
            addressPrefix: sharedServicesSubnetPrefix
            networkSecurityGroup: {
              id: hubSharedServicesNsg.id
            }
          }
        }
      ],
      enableFirewall ? [
        {
          name: 'AzureFirewallSubnet'
          properties: {
            addressPrefix: azureFirewallSubnetPrefix
          }
        }
      ] : []
    )
  }
}

resource hubSharedServicesNsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: '${hubVnetName}-shared-nsg'
  location: location
  tags: tags
}

resource firewallPublicIp 'Microsoft.Network/publicIPAddresses@2023-05-01' = if (enableFirewall) {
  name: '${firewallName}-pip'
  location: location
  sku: {
    name: 'Standard'
  }
  zones: firewallZones
  tags: tags
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource firewall 'Microsoft.Network/azureFirewalls@2023-05-01' = if (enableFirewall) {
  name: firewallName
  location: location
  zones: firewallZones
  tags: tags
  properties: {
    ...(connectionMode == 'firewall' ? {
      networkRuleCollections: [{
        name: 'inter-spoke-https'
        properties: {
          priority: 200
          action: { type: 'Allow' }
          rules: [{
            name: 'workload-https'
            sourceAddresses: [spokeByName[spokeConnection.source].subnetPrefix]
            destinationAddresses: [spokeByName[spokeConnection.destination].subnetPrefix]
            destinationPorts: ['443']
            protocols: ['TCP']
          }]
        }
      }]
    } : {})
    sku: {
      name: 'AZFW_VNet'
      tier: firewallSkuTier
    }
    ipConfigurations: [
      {
        name: 'configuration'
        properties: {
          subnet: {
            id: '${hubVnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: firewallPublicIp.id
          }
        }
      }
    ]
  }
}

resource spokeVnets 'Microsoft.Network/virtualNetworks@2023-05-01' = [for (spoke, i) in spokes: {
  name: spoke.vnetName
  location: location
  tags: union(tags, spoke.tags)
  properties: {
    addressSpace: {
      addressPrefixes: [
        spoke.addressSpace
      ]
    }
    subnets: [
      {
        name: spoke.subnetName
        properties: {
          addressPrefix: spoke.subnetPrefix
          routeTable: enableFirewall ? {
            id: spokeRouteTables[i].id
          } : null
          networkSecurityGroup: {
            id: spokeNsgs[i].id
          }
        }
      }
    ]
  }
}]

resource spokeNsgs 'Microsoft.Network/networkSecurityGroups@2023-05-01' = [for spoke in spokes: {
  name: '${spoke.vnetName}-workload-nsg'
  location: location
  tags: union(tags, spoke.tags)
}]

resource spokeRouteTables 'Microsoft.Network/routeTables@2023-05-01' = [for spoke in spokes: if (enableFirewall) {
  name: '${spoke.vnetName}-rt'
  location: location
  tags: union(tags, spoke.tags)
  properties: {
    disableBgpRoutePropagation: false
    routes: [
      {
        name: 'default-to-firewall'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: firewall!.properties.ipConfigurations[0].properties.privateIPAddress
        }
      }
      ...(connectionMode == 'firewall' && contains(peers, spoke.name) ? [{
        name: 'inspect-to-${peers[spoke.name].name}'
        properties: {
          addressPrefix: peers[spoke.name].addressSpace
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: firewall!.properties.ipConfigurations[0].properties.privateIPAddress
        }
      }] : [])
    ]
  }
}]

resource hubToSpokePeerings 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = [for (spoke, i) in spokes: {
  parent: hubVnet
  name: 'peer-${hubVnetName}-to-${spoke.vnetName}'
  properties: {
    remoteVirtualNetwork: {
      id: spokeVnets[i].id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: enableGatewayTransit
    useRemoteGateways: false
  }
}]

resource spokeToHubPeerings 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = [for (spoke, i) in spokes: {
  parent: spokeVnets[i]
  name: 'peer-${spoke.vnetName}-to-${hubVnetName}'
  properties: {
    remoteVirtualNetwork: {
      id: hubVnet.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: allowGatewayTransitToSpokes
  }
}]

module direct '../direct-peering.bicep' = if (connectionMode == 'direct') {
  name: 'direct-${uniqueString(deployment().name)}'
  params: {
    sourceVnetName: spokeByName[spokeConnection.source].vnetName
    targetVnetName: spokeByName[spokeConnection.destination].vnetName
    sourceSpokeName: spokeConnection.source
    targetSpokeName: spokeConnection.destination
  }
  dependsOn: [hubToSpokePeerings, spokeToHubPeerings]
}

resource resourceGroupLock 'Microsoft.Authorization/locks@2020-05-01' = if (enableResourceLock) {
  name: 'lock-network-topology'
  properties: {
    level: 'CanNotDelete'
    notes: 'Protects hub-spoke networking resources from accidental deletion.'
  }
}

output hubVnetId string = hubVnet.id
output hubVnetNameOutput string = hubVnet.name
output firewallId string = enableFirewall ? firewall.id : ''
output firewallPrivateIp string = enableFirewall ? firewall!.properties.ipConfigurations[0].properties.privateIPAddress : ''
output spokeVnetIds array = [for spoke in spokes: { name: spoke.name, id: resourceId('Microsoft.Network/virtualNetworks', spoke.vnetName) }]
output spokeSubnetIds array = [for spoke in spokes: { name: spoke.name, subnetId: '${resourceId('Microsoft.Network/virtualNetworks', spoke.vnetName)}/subnets/${spoke.subnetName}' }]
