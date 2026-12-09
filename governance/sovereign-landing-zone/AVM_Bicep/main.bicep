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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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
    enableTelemetry: enableAvmTelemetry

    name: logName
    location: location
    skuName: 'PerGB2018'
    dataRetention: 365
    tags: tags
  }
}

// Policy assignment — Allowed locations (sovereign guardrail)
module allowedLocationsPolicyAvm 'br/public:avm/res/authorization/policy-assignment/sub-scope:0.1.0' = {
  name: 'avm-${uniqueString(deployment().name, 'sovereign-allowed-locations', 'allowedLocationsPolicy')}'
  params: {
    name: 'sovereign-allowed-locations'
    location: location
    managedIdentities: {
      systemAssigned: true
    }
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
    enableTelemetry: enableAvmTelemetry
  }
}
