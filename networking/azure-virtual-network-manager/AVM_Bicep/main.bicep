// This pinned AVM release is marked orphaned in the Microsoft index and remains available in MCR.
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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'vnetmgr'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module networkManagerAvm 'br/public:avm/res/network/network-manager:0.6.1' = {
  name: 'avm-${uniqueString(deployment().name, 'vnm-${environment}', 'networkManager')}'
  params: {
    name: 'vnm-${environment}'
    location: location
    tags: tags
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
    enableTelemetry: enableAvmTelemetry
  }
}

resource networkManager 'Microsoft.Network/networkManagers@2023-04-01' existing = {
  name: 'vnm-${environment}'
}

output networkManagerId string = networkManager.id
