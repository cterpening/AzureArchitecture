param environment string
param location string
param tags object
param vnetId string
param gatewayTableName string
param backendTableName string
param gatewayPrefix string
param backendPrefix string
param backendIp string
param sshPublicKey string
param adminUsername string = 'azureuser'

resource publicIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-firewall-${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource firewall 'Microsoft.Network/azureFirewalls@2024-05-01' = {
  name: 'afw-appgw-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'AZFW_VNet', tier: 'Standard' }
    ipConfigurations: [
      {
        name: 'firewall-ip'
        properties: {
          subnet: { id: '${vnetId}/subnets/AzureFirewallSubnet' }
          publicIPAddress: { id: publicIp.id }
        }
      }
    ]
    networkRuleCollections: [
      {
        name: 'gateway-to-backend'
        properties: {
          priority: 100
          action: { type: 'Allow' }
          rules: [
            {
              name: 'gateway-http'
              sourceAddresses: [gatewayPrefix]
              destinationAddresses: [backendIp]
              destinationPorts: ['80']
              protocols: ['TCP']
            }
          ]
        }
      }
    ]
  }
}

resource gatewayTable 'Microsoft.Network/routeTables@2024-05-01' existing = { name: gatewayTableName }
resource backendTable 'Microsoft.Network/routeTables@2024-05-01' existing = { name: backendTableName }

resource gatewayRoute 'Microsoft.Network/routeTables/routes@2024-05-01' = {
  parent: gatewayTable
  name: 'to-backend'
  properties: {
    addressPrefix: backendPrefix
    nextHopType: 'VirtualAppliance'
    nextHopIpAddress: firewall.properties.ipConfigurations[0].properties.privateIPAddress
  }
}

resource backendRoutes 'Microsoft.Network/routeTables/routes@2024-05-01' = [for route in [
  { name: 'to-gateway', prefix: gatewayPrefix }
  { name: 'outbound', prefix: '0.0.0.0/0' }
]: {
  parent: backendTable
  name: route.name
  properties: {
    addressPrefix: route.prefix
    nextHopType: 'VirtualAppliance'
    nextHopIpAddress: firewall.properties.ipConfigurations[0].properties.privateIPAddress
  }
}]

resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = {
  name: 'nic-appgw-backend-${environment}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'private'
        properties: {
          subnet: { id: '${vnetId}/subnets/snet-backend' }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: backendIp
        }
      }
    ]
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-appgw-backend-${environment}'
  location: location
  tags: tags
  properties: {
    hardwareProfile: { vmSize: 'Standard_B2s' }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: 'ubuntu-24_04-lts'
        sku: 'server'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        caching: 'ReadWrite'
        managedDisk: { storageAccountType: 'Standard_LRS' }
      }
    }
    osProfile: {
      computerName: 'appgw-backend'
      adminUsername: adminUsername
      customData: base64(loadTextContent('../backend-cloud-init.yaml'))
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: sshPublicKey }] }
      }
    }
    networkProfile: { networkInterfaces: [{ id: nic.id }] }
  }
}
