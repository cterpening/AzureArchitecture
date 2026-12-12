type siteConfig = {
  name: string
  region: string
  resource_group: string
  hub_vnet_id: string
  production_subnet_id: string
  production_subnet_cidr: string
  perimeter_network: string
  perimeter_cidr: string
  firewall_private_ip: string
  @minLength(1)
  vendor_networks: string[]
  @minLength(1)
  sap_app_ips: string[]
  @minLength(2)
  @maxLength(2)
  dispatchers: string[]
  router_ip: string
  connector_ip: string
  workspace_id: string
  size: string
  gallery_image_ids: { dispatcher: string, router: string, connector: string }
}
param site siteConfig
@secure()
param sshPublicKey string
param tags object = {}
var commonTags = union({
  Environment: 'prod'
  Workload: 'SAPInternet'
  ManagedBy: 'Bicep'
  Owner: 'SAP Basis'
  CostCenter: 'EnterpriseApps'
  DataClassification: 'Confidential'
}, tags)
var nodes = [
  { name: 'dispatcher1', zone: '1', ip: site.dispatchers[0], image: site.gallery_image_ids.dispatcher, perimeter: false }
  { name: 'dispatcher2', zone: '2', ip: site.dispatchers[1], image: site.gallery_image_ids.dispatcher, perimeter: false }
  { name: 'router', zone: '1', ip: site.router_ip, image: site.gallery_image_ids.router, perimeter: true }
  { name: 'connector', zone: '2', ip: site.connector_ip, image: site.gallery_image_ids.connector, perimeter: true }
]
var valid = toLower(site.resource_group) == toLower(resourceGroup().name) && site.dispatchers[0] != site.dispatchers[1] && site.router_ip != site.connector_ip && !contains(map(site.vendor_networks, prefix => int(split(prefix,'/')[1]) == 0),true) && !contains(map(nodes, node => !contains(toLower(node.image),'/versions/') || contains(toLower(node.image),'/latest')),true)
resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: '${site.name}-perimeter'
  location: site.region
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'SAP-support-SNC'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3299'
          sourceAddressPrefixes: concat(site.vendor_networks,[site.firewall_private_ip])
          destinationAddressPrefix: site.router_ip
        }
      }
      {
        name: 'deny-inbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}
resource routes 'Microsoft.Network/routeTables@2024-05-01' = {
  name: '${site.name}-perimeter'
  location: site.region
  tags: commonTags
  properties: {
    routes: [for route in [{ name: 'internet', prefix: '0.0.0.0/0' }, { name: 'production', prefix: site.production_subnet_cidr }]: {
      name: route.name
      properties: { addressPrefix: route.prefix, nextHopType: 'VirtualAppliance', nextHopIpAddress: site.firewall_private_ip }
    }]
  }
}
resource perimeter 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: valid ? site.perimeter_network : fail('Supply distinct private hosts, approved vendor prefixes, pinned images and the workload group.')
  location: site.region
  tags: commonTags
  properties: {
    addressSpace: { addressPrefixes: [site.perimeter_cidr] }
    subnets: [{
      name: 'sap-perimeter'
      properties: {
        addressPrefix: site.perimeter_cidr
        defaultOutboundAccess: false
        routeTable: { id: routes.id }
        networkSecurityGroup: { id: nsg.id }
      }
    }]
  }
}
resource link 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: perimeter
  name: 'to-hub'
  properties: {
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
    remoteVirtualNetwork: { id: site.hub_vnet_id }
  }
}
resource nics 'Microsoft.Network/networkInterfaces@2024-05-01' = [for node in nodes: {
  name: '${site.name}-${node.name}'
  location: site.region
  tags: commonTags
  properties: {
    ipConfigurations: [{
      name: 'private'
      properties: {
        privateIPAddress: node.ip
        privateIPAllocationMethod: 'Static'
        subnet: { id: node.perimeter ? '${perimeter.id}/subnets/sap-perimeter' : site.production_subnet_id }
      }
    }]
  }
}]
resource machines 'Microsoft.Compute/virtualMachines@2024-07-01' = [for (node,index) in nodes: {
  name: '${site.name}-${node.name}'
  location: site.region
  tags: commonTags
  zones: [node.zone]
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: site.size }
    networkProfile: { networkInterfaces: [{ id: nics[index].id }] }
    osProfile: {
      computerName: '${site.name}-${node.name}'
      adminUsername: 'sapadmin'
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [{ path: '/home/sapadmin/.ssh/authorized_keys', keyData: sshPublicKey }] }
      }
    }
    storageProfile: {
      imageReference: { id: node.image }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'Premium_LRS' } }
    }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}]
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for (node,index) in nodes: {
  name: 'sap-vm-metrics'
  scope: machines[index]
  properties: {
    workspaceId: site.workspace_id
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}]
output perimeterVnetId string = perimeter.id
