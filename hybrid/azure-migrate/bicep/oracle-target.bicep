@export()
type oracleProfile = {
  name: string
  imageId: string
  sshPublicKey: string
  vmSize: string
  zone: string
  hubResourceGroup: string
  hubVnet: string
  hubApplianceIp: string
  targetVnetCidr: string
  targetSubnetCidr: string
  targetAddress: string
  sourceCidr: string
  managementCidr: string
  @minValue(1)
  @maxValue(65535)
  listenerPort: int
  @minValue(1)
  dataDiskGiB: int
  @minValue(1)
  recoveryDiskGiB: int
}

param target oracleProfile
param location string
param tags object

resource routes 'Microsoft.Network/routeTables@2023-11-01' = {
  name: 'rt-${target.name}'
  location: location
  tags: tags
  properties: {
    routes: [{
      name: 'source-database'
      properties: {
        addressPrefix: target.sourceCidr
        nextHopType: 'VirtualAppliance'
        nextHopIpAddress: target.hubApplianceIp
      }
    }]
  }
}

var ingress = [
  { name: 'listener', priority: 100, source: target.sourceCidr, port: string(target.listenerPort), access: 'Allow', protocol: 'Tcp' }
  { name: 'admin', priority: 110, source: target.managementCidr, port: '22', access: 'Allow', protocol: 'Tcp' }
  { name: 'deny', priority: 4096, source: '*', port: '*', access: 'Deny', protocol: '*' }
]

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-${target.name}'
  location: location
  tags: tags
  properties: {
    securityRules: [for rule in ingress: {
      name: rule.name
      properties: {
        priority: rule.priority
        direction: 'Inbound'
        access: rule.access
        protocol: rule.protocol
        sourceAddressPrefix: rule.source
        sourcePortRange: '*'
        destinationAddressPrefix: '*'
        destinationPortRange: rule.port
      }
    }]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-${target.name}'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: [target.targetVnetCidr] }
    subnets: [{
      name: 'database'
      properties: {
        addressPrefix: target.targetSubnetCidr
        routeTable: { id: routes.id }
        networkSecurityGroup: { id: nsg.id }
      }
    }]
  }
}

resource peer 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = {
  name: 'to-migration-hub'
  parent: vnet
  properties: {
    remoteVirtualNetwork: {
      id: resourceId(target.hubResourceGroup, 'Microsoft.Network/virtualNetworks', target.hubVnet)
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
  }
}

module hubPeer 'oracle-hub-peer.bicep' = {
  name: 'return-${target.name}'
  scope: resourceGroup(target.hubResourceGroup)
  params: {
    hubVnet: target.hubVnet
    targetVnetId: vnet.id
    targetName: target.name
  }
  dependsOn: [peer]
}

resource nic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-${target.name}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [{
      name: 'database'
      properties: {
        subnet: { id: '${vnet.id}/subnets/database' }
        privateIPAllocationMethod: 'Static'
        privateIPAddress: target.targetAddress
      }
    }]
  }
}

var diskLayout = [
  { name: 'data', size: target.dataDiskGiB, lun: 0 }
  { name: 'recovery', size: target.recoveryDiskGiB, lun: 1 }
]
resource disks 'Microsoft.Compute/disks@2024-03-02' = [for item in diskLayout: {
  name: 'disk-${target.name}-${item.name}'
  location: location
  zones: [target.zone]
  tags: tags
  sku: { name: 'Premium_LRS' }
  properties: {
    diskSizeGB: item.size
    creationData: { createOption: 'Empty' }
  }
}]

resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: target.name
  location: location
  zones: [target.zone]
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: target.vmSize }
    storageProfile: {
      imageReference: {
        id: contains(toLower(target.imageId), '/versions/') && !endsWith(toLower(target.imageId), '/latest') ? target.imageId : fail('Supply an explicit gallery image version.')
      }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'Premium_LRS' } }
      dataDisks: [for (item, i) in diskLayout: {
        name: disks[i].name
        lun: item.lun
        createOption: 'Attach'
        caching: 'None'
        managedDisk: { id: disks[i].id }
      }]
    }
    osProfile: {
      computerName: target.name
      adminUsername: 'migrationops'
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [{
            path: '/home/migrationops/.ssh/authorized_keys'
            keyData: target.sshPublicKey
          }]
        }
      }
    }
    networkProfile: { networkInterfaces: [{ id: nic.id }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}
