@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed([
  'dev'
  'staging'
  'prod'
])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Administrator login username for MySQL Flexible Server')
param adminUsername string = 'mysqladmin'

@description('Administrator login password for MySQL Flexible Server (min 8 chars)')
@secure()
@minLength(8)
param adminPassword string

@description('SKU tier and compute size for MySQL Flexible Server')
param skuName string = 'Standard_B1ms'

@description('Enable High Availability (SameZone) for the MySQL Flexible Server')
param enableHa bool = false

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Additional custom tags')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Internal'
  },
  tags
)

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var mysqlServerName = 'mysql-${projectName}-${resourceSuffix}'
var databaseName = '${projectName}db'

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

// MySQL uses 32 GiB, the 360-IOPS baseline and storage autogrowth. AVM 0.5.0 leaves the existing Defender configuration under operator control.
module mysqlServerAvm 'br/public:avm/res/db-for-my-sql/flexible-server:0.5.0' = {
  name: 'avm-${uniqueString(deployment().name, mysqlServerName, 'mysqlServer')}'
  params: {
    storageSizeGB: 32
    storageIOPS: 360
    storageAutoGrow: 'Enabled'
    storageAutoIoScaling: 'Disabled'
    backupRetentionDays: 7
    geoRedundantBackup: 'Disabled'
    highAvailability: enableHa ? 'SameZone' : 'Disabled'
    availabilityZone: '1'
    name: mysqlServerName
    location: location
    tags: commonTags
    skuName: skuName
    tier: startsWith(skuName, 'Standard_B') || startsWith(skuName, 'B_') ? 'Burstable' : 'GeneralPurpose'
    administratorLogin: adminUsername
    administratorLoginPassword: adminPassword
    version: '8.0.21'
    enableTelemetry: enableAvmTelemetry
  }
}

resource mysqlServer 'Microsoft.DBforMySQL/flexibleServers@2023-06-30' existing = {
  name: mysqlServerName
}

resource configSecureTransport 'Microsoft.DBforMySQL/flexibleServers/configurations@2023-06-30' = {
  parent: mysqlServer
  name: 'require_secure_transport'
  properties: {
    value: 'ON'
    source: 'user-override'
  }
  dependsOn: [
    mysqlServerAvm
  ]
}

resource configBufferPool 'Microsoft.DBforMySQL/flexibleServers/configurations@2023-06-30' = {
  parent: mysqlServer
  name: 'innodb_buffer_pool_size'
  properties: {
    value: '134217728'
    source: 'user-override'
  }
  dependsOn: [
    mysqlServerAvm
  ]
}

resource mysqlDatabase 'Microsoft.DBforMySQL/flexibleServers/databases@2023-06-30' = {
  parent: mysqlServer
  name: databaseName
  properties: {
    charset: 'utf8mb4'
    collation: 'utf8mb4_unicode_ci'
  }
  dependsOn: [
    mysqlServerAvm
  ]
}

resource mysqlDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-mysql-${resourceSuffix}'
  scope: mysqlServer
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'MySqlAuditLogs'
        enabled: true
      }
      {
        category: 'MySqlSlowLogs'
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
    mysqlServerAvm
  ]
}

output resourceGroupName string = resourceGroup().name
output mysqlServerFqdn string = mysqlServer.properties.fullyQualifiedDomainName
output databaseName string = mysqlDatabase.name
output logAnalyticsWorkspaceId string = logAnalytics.id
