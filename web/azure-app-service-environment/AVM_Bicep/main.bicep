@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'web-team@example.com'
@description('Cost center')
param costCenter string = 'CC-WEB-002'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

// ASE uses the platform frontend scale factor of 15 and default upgrade preference, with the starter's original single-zone setting.
module aseAvm 'br/public:avm/res/web/hosting-environment:0.5.1' = {
  name: 'avm-${uniqueString(deployment().name, 'ase-${environment}', 'ase')}'
  params: {
    zoneRedundant: false
    clusterSettings: []
    subnetResourceId: vnet.properties.subnets[0].id
    kind: 'ASEv3'
    name: 'ase-${environment}'
    location: location
    tags: tags
    internalLoadBalancingMode: 'Web, Publishing'
    enableTelemetry: enableAvmTelemetry
  }
}

resource ase 'Microsoft.Web/hostingEnvironments@2022-09-01' existing = {
  name: 'ase-${environment}'
}

output aseId string = ase.id
