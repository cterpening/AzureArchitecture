@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'db-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DB-003'
@secure()
@description('Admin password')
param adminPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'postgresql-geo'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-pg-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

module pgServerAvm 'br/public:avm/res/db-for-postgre-sql/flexible-server:0.16.2' = {
  name: 'avm-${uniqueString(deployment().name, 'pg-primary-${environment}', 'pgServer')}'
  params: {
    enableAdvancedThreatProtection: false
    publicNetworkAccess: 'Enabled'
    authConfig: {
      passwordAuth: 'Enabled'
      activeDirectoryAuth: 'Disabled'
    }
    maintenanceWindow: {
      customWindow: 'Disabled'
    }
    storageSizeGB: 32
    backupRetentionDays: 7
    geoRedundantBackup: 'Enabled'
    highAvailability: 'ZoneRedundant'
    availabilityZone: -1
    name: 'pg-primary-${environment}'
    location: location
    tags: tags
    skuName: 'Standard_D2s_v3'
    tier: 'GeneralPurpose'
    administratorLogin: 'pgadmin'
    administratorLoginPassword: adminPassword
    version: '14'
    enableTelemetry: enableAvmTelemetry
  }
}

resource pgServer 'Microsoft.DBforPostgreSQL/flexibleServers@2023-03-01-preview' existing = {
  name: 'pg-primary-${environment}'
}

output pgFqdn string = pgServer.properties.fullyQualifiedDomainName
