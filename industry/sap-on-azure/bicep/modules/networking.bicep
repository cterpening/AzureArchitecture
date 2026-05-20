param location string
param projectName string
param environment string
param suffix string
param sapSidLower string
param vnetAddressSpace string
param subnetAppPrefix string
param subnetDbPrefix string
param subnetMgmtPrefix string
param subnetAnfPrefix string
param subnetBastionPrefix string
param enableBastion bool
param tags object

var vnetName = 'vnet-${projectName}-${environment}-${suffix}'

resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: concat([
      {
        name: 'snet-app'
        properties: {
          addressPrefix: subnetAppPrefix
          networkSecurityGroup: { id: nsgApp.id }
        }
      }
      {
        name: 'snet-db'
        properties: {
          addressPrefix: subnetDbPrefix
          networkSecurityGroup: { id: nsgDb.id }
        }
      }
      {
        name: 'snet-mgmt'
        properties: {
          addressPrefix: subnetMgmtPrefix
          networkSecurityGroup: { id: nsgMgmt.id }
        }
      }
      {
        name: 'snet-anf'
        properties: {
          addressPrefix: subnetAnfPrefix
          delegations: [
            {
              name: 'anf-delegation'
              properties: {
                serviceName: 'Microsoft.NetApp/volumes'
              }
            }
          ]
        }
      }
    ], enableBastion ? [
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: subnetBastionPrefix
        }
      }
    ] : [])
  }
}

resource nsgApp 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: 'nsg-app-${sapSidLower}-${environment}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'allow-ssh-from-mgmt'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: subnetMgmtPrefix
          destinationAddressPrefix: subnetAppPrefix
        }
      }
      {
        name: 'deny-all-inbound'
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

resource nsgDb 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: 'nsg-db-${sapSidLower}-${environment}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'allow-ssh-from-mgmt'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: subnetMgmtPrefix
          destinationAddressPrefix: subnetDbPrefix
        }
      }
      {
        name: 'deny-all-inbound'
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

resource nsgMgmt 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: 'nsg-mgmt-${sapSidLower}-${environment}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'deny-all-inbound'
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

output vnetId string = vnet.id
output subnetAppId string = vnet.properties.subnets[0].id
output subnetDbId string = vnet.properties.subnets[1].id
output subnetMgmtId string = vnet.properties.subnets[2].id
output subnetAnfId string = vnet.properties.subnets[3].id
