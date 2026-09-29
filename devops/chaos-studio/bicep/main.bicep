@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'chaos'

@description('Owner tag')
param owner string = 'sre-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-SRE-001'

var vnetName = 'vnet-${workload}-${environment}'
var experimentName = 'exp-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-default'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
    ]
  }
}

resource chaosExperiment 'Microsoft.Chaos/experiments@2023-04-01-preview' = {
  name: experimentName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    steps: [
      {
        name: 'step1'
        branches: [
          {
            name: 'branch1'
            actions: [
              {
                name: 'action1'
                type: 'delay'
                duration: 'PT1M'
              }
            ]
          }
        ]
      }
    ]
    selectors: []
  }
}

output vnetId string = vnet.id
output experimentId string = chaosExperiment.id
output experimentPrincipalId string = chaosExperiment.identity.principalId
