@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Subscription ID')
param subscriptionId string = subscription().subscriptionId
@description('Owner')
param owner string = 'network-team@example.com'
@description('Cost center')
param costCenter string = 'CC-NET-001'

var tags = {
  Environment: environment
  Workload: 'vnetmgr'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource networkManager 'Microsoft.Network/networkManagers@2023-04-01' = {
  name: 'vnm-${environment}'
  location: location
  tags: tags
  properties: {
    networkManagerScopes: {
      subscriptions: [
        '/subscriptions/${subscriptionId}'
      ]
    }
    networkManagerScopeAccesses: [
      'Connectivity'
      'SecurityAdmin'
    ]
    description: 'Virtual Network Manager for ${environment}'
  }
}

output networkManagerId string = networkManager.id
