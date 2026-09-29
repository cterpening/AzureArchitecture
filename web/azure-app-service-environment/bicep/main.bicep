@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'web-team@example.com'
@description('Cost center')
param costCenter string = 'CC-WEB-002'

var tags = {
  Environment: environment
  Workload: 'app-service-env'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-ase-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.30.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-ase'
        properties: {
          addressPrefix: '10.30.0.0/24'
          delegations: [
            {
              name: 'ase-delegation'
              properties: {
                serviceName: 'Microsoft.Web/hostingEnvironments'
              }
            }
          ]
        }
      }
    ]
  }
}

resource ase 'Microsoft.Web/hostingEnvironments@2022-09-01' = {
  name: 'ase-${environment}'
  location: location
  tags: tags
  kind: 'ASEV3'
  properties: {
    virtualNetwork: {
      id: vnet.properties.subnets[0].id
    }
    internalLoadBalancingMode: 'Web, Publishing'
  }
}

output aseId string = ase.id
