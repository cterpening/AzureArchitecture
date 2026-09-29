@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'avs'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var privateCloudName = 'avs-${workload}-${environment}'

resource privateCloud 'Microsoft.AVS/privateClouds@2023-03-01' = {
  name: privateCloudName
  location: location
  tags: tags
  sku: {
    name: 'av36'
  }
  properties: {
    networkBlock: '192.168.48.0/22'
    managementCluster: {
      clusterSize: 3
    }
    internet: 'Disabled'
  }
}
