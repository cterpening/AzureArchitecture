@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'network-team@example.com'
@description('Cost center')
param costCenter string = 'CC-NET-001'

var tags = {
  Environment: environment
  Workload: 'routeserver'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-routeserver-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.0.0.0/16'] }
    subnets: [
      {
        name: 'RouteServerSubnet'
        properties: { addressPrefix: '10.0.1.0/27' }
      }
    ]
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: 'pip-routeserver-${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource routeServer 'Microsoft.Network/virtualHubs@2023-04-01' = {
  name: 'rs-${environment}'
  location: location
  tags: tags
  properties: {
    sku: 'Standard'
    allowBranchToBranchTraffic: true
  }
}

resource interface 'Microsoft.Network/virtualHubs/ipConfigurations@2023-04-01' = {
  parent: routeServer
  name: 'route-server-ipconfig'
  properties: {
    publicIPAddress: { id: pip.id }
    subnet: { id: '${vnet.id}/subnets/RouteServerSubnet' }
  }
}

output routeServerId string = routeServer.id
