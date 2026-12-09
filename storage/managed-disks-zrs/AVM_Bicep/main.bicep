targetScope = 'resourceGroup'

param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'disks-zrs'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'
@description('Allow the disk modules to emit AVM usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var disks = [
  { role: 'os', sizeGiB: 128 }
  { role: 'data', sizeGiB: 512 }
]

module disk 'br/public:avm/res/compute/disk:0.6.1' = [for item in disks: {
  name: 'disk-${item.role}-${uniqueString(deployment().name, environment)}'
  params: {
    name: 'disk-${item.role}-zrs-${environment}'
    location: location
    tags: tags
    sku: 'Premium_ZRS'
    createOption: 'Empty'
    diskSizeGB: item.sizeGiB
    availabilityZone: -1
    networkAccessPolicy: 'AllowAll'
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}]
