@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('VNet address space')
param vnetAddressSpace string = '10.0.0.0/16'

@description('PostgreSQL delegated subnet prefix')
param pgSubnetPrefix string = '10.0.1.0/24'

@description('PostgreSQL major version')
@allowed(['14', '15', '16'])
param pgVersion string = '16'

@description('Administrator login name')
param pgAdminLogin string = 'pgadmin'

@description('Administrator password')
@secure()
param pgAdminPassword string

@description('SKU name (e.g. B_Standard_B1ms, GP_Standard_D4s_v3)')
param pgSkuName string = 'B_Standard_B1ms'

@description('Storage in MB')
param pgStorageMb int = 32768

@description('Backup retention days')
param backupRetentionDays int = 7

@description('Geo-redundant backup')
param geoRedundantBackup bool = false

@description('High availability mode: Disabled | SameZone | ZoneRedundant')
@allowed(['Disabled', 'SameZone', 'ZoneRedundant'])
param haMode string = 'Disabled'

@description('Application database name')
param dbName string = 'appdb'

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'
var pgServerName = 'psql-${projectName}-${environment}-${resourceSuffix}'
var pgDnsZoneName = '${projectName}.private.postgres.database.azure.com'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// ---------------------------------------------------------------------------
// Key Vault
// ---------------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// VNet + delegated subnet
// ---------------------------------------------------------------------------

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-pg'
        properties: {
          addressPrefix: pgSubnetPrefix
          delegations: [
            {
              name: 'fs'
              properties: {
                serviceName: 'Microsoft.DBforPostgreSQL/flexibleServers'
              }
            }
          ]
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Private DNS zone
// ---------------------------------------------------------------------------

resource pgDnsZone 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: pgDnsZoneName
  location: 'global'
  tags: commonTags
}

resource pgDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = {
  name: 'pg-dns-link'
  parent: pgDnsZone
  location: 'global'
  properties: {
    virtualNetwork: {
      id: vnet.id
    }
    registrationEnabled: false
  }
}

// ---------------------------------------------------------------------------
// PostgreSQL Flexible Server
// ---------------------------------------------------------------------------

module pgServerAvm 'br/public:avm/res/db-for-postgre-sql/flexible-server:0.16.2' = {
  name: 'avm-${uniqueString(deployment().name, pgServerName, 'pgServer')}'
  params: {
    enableAdvancedThreatProtection: false
    publicNetworkAccess: 'Disabled'
    authConfig: {
      activeDirectoryAuth: 'Enabled'
      passwordAuth: 'Enabled'
      tenantId: subscription().tenantId
    }
    maintenanceWindow: {
      customWindow: 'Enabled'
      dayOfWeek: 0
      startHour: 2
      startMinute: 0
    }
    storageSizeGB: pgStorageMb / 1024
    backupRetentionDays: backupRetentionDays
    geoRedundantBackup: geoRedundantBackup ? 'Enabled' : 'Disabled'
    highAvailability: haMode
    highAvailabilityZone: empty(haMode != 'Disabled' ? '2' : '') ? -1 : int(haMode != 'Disabled' ? '2' : '')
    delegatedSubnetResourceId: '${vnet.id}/subnets/snet-pg'
    privateDnsZoneArmResourceId: pgDnsZone.id
    availabilityZone: int('1')
    name: pgServerName
    location: location
    tags: commonTags
    skuName: pgSkuName
    tier: startsWith(pgSkuName, 'B_')
      ? 'Burstable'
      : startsWith(pgSkuName, 'GP_') ? 'GeneralPurpose' : 'MemoryOptimized'
    version: pgVersion
    administratorLogin: pgAdminLogin
    administratorLoginPassword: pgAdminPassword
    enableTelemetry: enableAvmTelemetry
  }
  dependsOn: [
    pgDnsLink
  ]
}

resource pgServer 'Microsoft.DBforPostgreSQL/flexibleServers@2023-06-01-preview' existing = {
  name: pgServerName
}

// Server configurations
resource sslMinVersion 'Microsoft.DBforPostgreSQL/flexibleServers/configurations@2023-06-01-preview' = {
  name: 'ssl_min_protocol_version'
  parent: pgServer
  properties: {
    value: 'TLSv1.2'
    source: 'user-override'
  }
  dependsOn: [
    pgServerAvm
  ]
}

resource logConnections 'Microsoft.DBforPostgreSQL/flexibleServers/configurations@2023-06-01-preview' = {
  name: 'log_connections'
  parent: pgServer
  properties: {
    value: 'on'
    source: 'user-override'
  }
  dependsOn: [
    pgServerAvm
  ]
}

// Application database
resource appDatabase 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2023-06-01-preview' = {
  name: dbName
  parent: pgServer
  properties: {
    charset: 'UTF8'
    collation: 'en_US.utf8'
  }
  dependsOn: [
    pgServerAvm
  ]
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource pgDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-pg-${resourceSuffix}'
  scope: pgServer
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'PostgreSQLLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    pgServerAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output postgresqlServerName string = pgServer.name
output postgresqlFqdn string = pgServer.properties.fullyQualifiedDomainName
output postgresqlDatabaseName string = appDatabase.name
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
output vnetId string = vnet.id
