@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'network-team@example.com'
@description('Cost center')
param costCenter string = 'CC-NET-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'ilb'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-ilb-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'snet-backend'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
    ]
  }
}

// The load balancer module preserves the original frontend placement and backend pool identifiers. Probes and load-balancing rules explicitly request the standard service defaults where the original omitted them.
module ilbAvm 'br/public:avm/res/network/load-balancer:0.8.0' = {
  name: 'avm-${uniqueString(deployment().name, 'ilb-${environment}', 'ilb')}'
  params: {
    skuName: 'Standard'
    frontendIPConfigurations: [
      {
        name: 'frontend'
        subnetResourceId: '${vnet.id}/subnets/snet-backend'
        availabilityZones: []
      }
    ]
    loadBalancingRules: [
      {
        name: 'lb-rule-80'
        frontendIPConfigurationName: 'frontend'
        backendAddressPoolName: 'backend-pool'
        probeName: 'health-probe'
        protocol: 'Tcp'
        frontendPort: 80
        backendPort: 80
        disableOutboundSnat: false
      }
    ]
    probes: [
      {
        name: 'health-probe'
        protocol: 'Tcp'
        port: 80
        intervalInSeconds: 15
        numberOfProbes: 2
      }
    ]
    name: 'ilb-${environment}'
    location: location
    tags: tags
    backendAddressPools: [
      {
        name: 'backend-pool'
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource ilb 'Microsoft.Network/loadBalancers@2023-04-01' existing = {
  name: 'ilb-${environment}'
}

output lbId string = ilb.id
