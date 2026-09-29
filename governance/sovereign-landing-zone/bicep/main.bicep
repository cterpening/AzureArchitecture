targetScope = 'subscription'

@description('Azure region for sovereign workloads (government cloud region)')
param location string = 'usgovvirginia'

@description('Environment tag value')
param environment string = 'prod'

@description('Workload name')
param workload string = 'sovereign-lz'

@description('Owner tag value')
param owner string = 'cloud-governance'

@description('Cost center tag value')
param costCenter string = 'CC-GOV-001'

@description('Data classification tag value')
param dataClassification string = 'Confidential'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var rgName = 'rg-${workload}-${environment}'
var logName = 'log-${workload}-${environment}'
var kvName = 'kv-${workload}-${environment}'

resource resourceGroup 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: rgName
  location: location
  tags: tags
}

module logAnalytics 'br/public:avm/res/operational-insights/workspace:0.3.4' = {
  name: 'log-deploy'
  scope: resourceGroup
  params: {
    name: logName
    location: location
    skuName: 'PerGB2018'
    dataRetention: 365
    tags: tags
  }
}

// Policy assignment — Allowed locations (sovereign guardrail)
resource allowedLocationsPolicy 'Microsoft.Authorization/policyAssignments@2022-06-01' = {
  name: 'sovereign-allowed-locations'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    displayName: 'Sovereign — Allowed locations'
    policyDefinitionId: '/providers/Microsoft.Authorization/policyDefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c'
    parameters: {
      listOfAllowedLocations: {
        value: [
          'usgovvirginia'
          'usgovtexas'
          'usgovarizona'
        ]
      }
    }
  }
}
