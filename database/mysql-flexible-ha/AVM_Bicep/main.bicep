@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'mysql-ha'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@secure()
param adminPassword string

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

// MySQL uses 32 GiB, the 360-IOPS baseline and storage autogrowth. AVM 0.5.0 leaves the existing Defender configuration under operator control.
module mysqlServerAvm 'br/public:avm/res/db-for-my-sql/flexible-server:0.5.0' = {
  name: 'avm-${uniqueString(deployment().name, 'mysql-${workload}-${environment}', 'mysqlServer')}'
  params: {
    storageSizeGB: 32
    storageIOPS: 360
    storageAutoGrow: 'Enabled'
    storageAutoIoScaling: 'Disabled'
    backupRetentionDays: 7
    geoRedundantBackup: 'Enabled'
    highAvailability: 'ZoneRedundant'
    highAvailabilityZone: '2'
    availabilityZone: '1'
    name: 'mysql-${workload}-${environment}'
    location: location
    tags: tags
    skuName: 'Standard_D2ds_v4'
    tier: 'GeneralPurpose'
    administratorLogin: 'mysqladmin'
    administratorLoginPassword: adminPassword
    version: '8.0.21'
    enableTelemetry: enableAvmTelemetry
  }
}
