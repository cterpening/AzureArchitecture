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
  Workload: 'cyclecloud'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'stcc${environment}${take(uniqueString(resourceGroup().id), 6)}'
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: { minimumTlsVersion: 'TLS1_2' }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-cyclecloud-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.0.0.0/16'] }
    subnets: [
      {
        name: 'snet-cyclecloud'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
      {
        name: 'snet-compute'
        properties: {
          addressPrefix: '10.0.2.0/24'
        }
      }
    ]
  }
}

output storageAccountId string = storage.id
output vnetId string = vnet.id
