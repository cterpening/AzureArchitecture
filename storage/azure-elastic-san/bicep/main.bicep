@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'elastic-san'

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

var esanName = 'esan-${workload}-${environment}'
var vgName = 'esan-vg-${environment}'
var volName = 'esan-vol-${environment}'

resource elasticSan 'Microsoft.ElasticSan/elasticSans@2023-01-01' = {
  name: esanName
  location: location
  tags: tags
  properties: {
    baseSizeTiB: 1
    extendedCapacitySizeTiB: 0
    sku: {
      name: 'Premium_LRS'
    }
  }
}

resource volumeGroup 'Microsoft.ElasticSan/elasticSans/volumeGroups@2023-01-01' = {
  parent: elasticSan
  name: vgName
  properties: {
    protocolType: 'iSCSI'
    encryption: 'EncryptionAtRestWithPlatformKey'
  }
}

resource volume 'Microsoft.ElasticSan/elasticSans/volumeGroups/volumes@2023-01-01' = {
  parent: volumeGroup
  name: volName
  properties: {
    sizeGiB: 256
  }
}
