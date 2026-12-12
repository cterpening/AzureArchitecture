import { internetEdgeConfig } from './internet-edge-type.bicep'
param internetEdge internetEdgeConfig?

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
param landscapeNetworking bool = false
param fenceHana bool = false
import { sapApplicationSettings } from './sap-application-type.bicep'
param sapApplication sapApplicationSettings?
param replicationPeerPrefix string?
param ascsInstance int = 0

func inbound(name string, priority int, source string, target string, ports string[], protocol string) object => {
  name: name
  properties: {
    priority: priority
    direction: 'Inbound'
    access: 'Allow'
    protocol: protocol
    sourcePortRange: '*'
    destinationPortRanges: ports
    sourceAddressPrefix: source
    destinationAddressPrefix: target
  }
}

var vnetName = 'vnet-${projectName}-${environment}-${suffix}'

resource returnRoute 'Microsoft.Network/routeTables@2024-05-01' = if (internetEdge != null) {
  name: 'rt-sap-perimeter-${sapSidLower}-${environment}'
  location: location
  tags: tags
  properties: {
    routes: [{
      name: 'perimeter-via-firewall'
      properties: { addressPrefix: internetEdge!.perimeter_cidr, nextHopType: 'VirtualAppliance', nextHopIpAddress: internetEdge!.firewall_ip }
    }]
  }
}
var edgeRules = internetEdge == null ? [] : [
  { name: 'web-dispatcher-tls', priority: 200, source: internetEdge!.gateway_subnet, targets: internetEdge!.dispatcher_ips, port: '443' }
  { name: 'support-to-application', priority: 210, source: internetEdge!.router_ip, targets: internetEdge!.sap_app_ips, port: '3200' }
  { name: 'connector-to-application', priority: 220, source: internetEdge!.connector_ip, targets: internetEdge!.sap_app_ips, port: '44300' }
]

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
          ...(internetEdge != null ? { routeTable: { id: returnRoute!.id } } : {})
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
      ...map(edgeRules, rule => {
        name: rule.name
        properties: {
          priority: rule.priority
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: rule.port
          sourceAddressPrefix: rule.source
          destinationAddressPrefixes: rule.targets
        }
      })
      ...(landscapeNetworking ? [
        inbound('landscape-sap-from-app', 110, subnetAppPrefix, subnetAppPrefix, ['3200-3299', '3600-3699', '4300-4399', '8000-8099'], 'Tcp')
        inbound('landscape-ascs-probe', 130, 'AzureLoadBalancer', subnetAppPrefix, sapApplication == null ? [string(62100 + ascsInstance)] : [string(62100 + ascsInstance),string(62100 + ((ascsInstance+1)%98)),'443'], 'Tcp')
        inbound('landscape-ascs-cluster', 140, subnetAppPrefix, subnetAppPrefix, ['5405'], 'Udp')
      ] : [])
      ...(sapApplication != null ? [
        {
          name: 'private-web-dispatchers'
          properties: {
            priority: 180
            direction: 'Inbound'
            access: 'Allow'
            protocol: 'Tcp'
            sourcePortRange: '*'
            destinationPortRange: '443'
            sourceAddressPrefixes: sapApplication!.client_prefixes
            destinationAddressPrefixes: sapApplication!.dispatcher_ips
          }
        }
        inbound('sap-enqueue-replication',190,subnetAppPrefix,subnetAppPrefix,['39${padLeft(string(ascsInstance),2,'0')}','39${padLeft(string((ascsInstance+1)%98),2,'0')}'],'Tcp')
      ] : [])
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
      ...(landscapeNetworking || fenceHana ? [
        inbound('landscape-hana-from-app', 110, subnetAppPrefix, subnetDbPrefix, ['30013-30015', '30040-30044', '1128', '1129'], 'Tcp')
        inbound('landscape-hana-replication', 120, subnetDbPrefix, subnetDbPrefix, ['40000-40099'], 'Tcp')
        inbound('landscape-hana-probe', 130, 'AzureLoadBalancer', subnetDbPrefix, [fenceHana ? '62500' : '62503'], 'Tcp')
        inbound('landscape-hana-cluster', 140, subnetDbPrefix, subnetDbPrefix, ['5405'], 'Udp')
      ] : [])
      ...(landscapeNetworking && replicationPeerPrefix != null ? [
        inbound('landscape-hana-dr', 150, replicationPeerPrefix!, subnetDbPrefix, ['40000-40099'], 'Tcp')
      ] : [])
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
output subnetAppId string = sapApplication == null ? vnet.properties.subnets[0].id : resourceId('Microsoft.Network/virtualNetworks/subnets', vnet.name, 'snet-app')
output subnetDbId string = vnet.properties.subnets[1].id
output subnetMgmtId string = vnet.properties.subnets[2].id
output subnetAnfId string = vnet.properties.subnets[3].id
