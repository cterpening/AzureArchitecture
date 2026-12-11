param location string
param environment string
param tags object
param sshPublicKey string

var inspectedBackend = !empty(sshPublicKey)
var gatewayPrefix = '10.0.1.0/24'
var backendPrefix = '10.0.3.0/24'
var backendIp = '10.0.3.4'

resource routeTables 'Microsoft.Network/routeTables@2024-05-01' = [for tier in ['gateway', 'backend']: if (inspectedBackend) {
  name: 'rt-appgw-${tier}-${environment}'
  location: location
  tags: tags
  properties: {}
}]

resource backendNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = if (inspectedBackend) {
  name: 'nsg-appgw-backend-${environment}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowGatewayHTTP'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: gatewayPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: backendIp
          destinationPortRange: '80'
        }
      }
      {
        name: 'DenyOtherInbound'
        properties: {
          priority: 110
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

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-appgw-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'snet-appgw'
        properties: {
          addressPrefix: gatewayPrefix
          ...(inspectedBackend ? { routeTable: { id: routeTables[0].id } } : {})
        }
      }
      ...(inspectedBackend ? [
        {
          name: 'AzureFirewallSubnet'
          properties: { addressPrefix: '10.0.2.0/26' }
        }
        {
          name: 'snet-backend'
          properties: {
            addressPrefix: backendPrefix
            routeTable: { id: routeTables[1].id }
            networkSecurityGroup: { id: backendNsg!.id }
          }
        }
      ] : [])
    ]
  }
}

module backend 'inspected-backend.bicep' = if (inspectedBackend) {
  name: 'inspected-backend-${environment}'
  params: {
    environment: environment
    location: location
    vnetId: vnet.id
    gatewayTableName: routeTables[0].name
    backendTableName: routeTables[1].name
    gatewayPrefix: gatewayPrefix
    backendPrefix: backendPrefix
    backendIp: backendIp
    sshPublicKey: sshPublicKey
    tags: tags
  }
}

output gatewaySubnetId string = '${vnet.id}/subnets/snet-appgw'
