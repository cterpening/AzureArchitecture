@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'disks-zrs'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

var tags = { Environment: environment, Workload: workload, ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification }

resource osDisk 'Microsoft.Compute/disks@2023-04-02' = {
  name: 'disk-os-zrs-${environment}'
  location: location
  tags: tags
  sku: { name: 'Premium_ZRS' }
  properties: {
    creationData: { createOption: 'Empty' }
    diskSizeGB: 128
  }
}

resource dataDisk 'Microsoft.Compute/disks@2023-04-02' = {
  name: 'disk-data-zrs-${environment}'
  location: location
  tags: tags
  sku: { name: 'Premium_ZRS' }
  properties: {
    creationData: { createOption: 'Empty' }
    diskSizeGB: 512
  }
}
