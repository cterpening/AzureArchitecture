@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'apim-internal'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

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

var vnetName = 'vnet-${workload}-${environment}'
var apimName = 'apim-${workload}-${environment}'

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
        name: 'snet-apim'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
    ]
  }
}

// The module sets the minimum management API version to 2021-08-01 unless configured otherwise. It retains the developer portal on supported SKUs, the original gateway networking, and Azure's service-managed TLS cipher configuration.
module apimAvm 'br/public:avm/res/api-management/service:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, apimName, 'apim')}'
  params: {
    skuCapacity: 1
    enableDeveloperPortal: true
    customProperties: {}
    subnetResourceId: '${vnet.id}/subnets/snet-apim'
    name: apimName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    sku: 'Developer'
    publisherName: 'Platform Team'
    publisherEmail: 'platform@example.com'
    virtualNetworkType: 'Internal'
    enableTelemetry: enableAvmTelemetry
  }
}
