@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'hpc-team@example.com'
@description('Cost center')
param costCenter string = 'CC-HPC-001'

var tags = {
  Environment: environment
  Workload: 'hpccache'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-hpccache-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.0.0.0/16'] }
    subnets: [
      {
        name: 'snet-hpccache'
        properties: { addressPrefix: '10.0.1.0/24' }
      }
    ]
  }
}

resource hpcCache 'Microsoft.StorageCache/caches@2023-05-01' = {
  name: 'hpccache-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard_2G'
  }
  properties: {
    cacheSizeGB: 3072
    subnet: '${vnet.id}/subnets/snet-hpccache'
  }
}

output hpcCacheId string = hpcCache.id
output hpcCacheMountAddresses array = hpcCache.properties.mountAddresses
