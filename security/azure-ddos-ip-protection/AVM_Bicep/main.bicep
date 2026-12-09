@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'security-team@example.com'
@description('Cost center')
param costCenter string = 'CC-SEC-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'ddos-protection'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module ddosPlanAvm 'br/public:avm/res/network/ddos-protection-plan:0.3.2' = {
  name: 'avm-${uniqueString(deployment().name, 'ddos-plan-${environment}', 'ddosPlan')}'
  params: {
    name: 'ddos-plan-${environment}'
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource ddosPlan 'Microsoft.Network/ddosProtectionPlans@2023-04-01' existing = {
  name: 'ddos-plan-${environment}'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-ddos-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.10.0.0/16'
      ]
    }
    enableDdosProtection: true
    ddosProtectionPlan: {
      id: ddosPlan.id
    }
    subnets: [
      {
        name: 'snet-public'
        properties: {
          addressPrefix: '10.10.1.0/24'
        }
      }
    ]
  }
  dependsOn: [
    ddosPlanAvm
  ]
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-ddos-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 90
  }
}

output ddosPlanId string = ddosPlan.id
output vnetId string = vnet.id
