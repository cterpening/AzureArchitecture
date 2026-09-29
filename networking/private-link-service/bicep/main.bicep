// Azure Private Link Service
// Pattern #161 — networking/private-link-service

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'plsvc'

@description('Owner tag.')
param owner string = 'network-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

var vnetName = 'vnet-${workload}-${environment}'
var lbName = 'lb-${workload}-${environment}'
var plsName = 'pls-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource vnet 'Microsoft.Network/virtualNetworks@2022-07-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'snet-provider'
        properties: {
          addressPrefix: '10.0.1.0/24'
          privateLinkServiceNetworkPolicies: 'Disabled'
        }
      }
    ]
  }
}

resource lb 'Microsoft.Network/loadBalancers@2022-07-01' = {
  name: lbName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    frontendIPConfigurations: [
      {
        name: 'frontend'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/snet-provider'
          }
        }
      }
    ]
  }
}

resource pls 'Microsoft.Network/privateLinkServices@2022-07-01' = {
  name: plsName
  location: location
  tags: tags
  properties: {
    loadBalancerFrontendIpConfigurations: [
      {
        id: lb.properties.frontendIPConfigurations[0].id
      }
    ]
    ipConfigurations: [
      {
        name: 'nat-primary'
        properties: {
          privateIPAddressVersion: 'IPv4'
          subnet: {
            id: '${vnet.id}/subnets/snet-provider'
          }
          primary: true
        }
      }
    ]
  }
}

output plsId string = pls.id
output plsAlias string = pls.properties.alias
