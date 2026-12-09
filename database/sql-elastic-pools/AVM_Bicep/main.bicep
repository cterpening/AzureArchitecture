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

@description('Log retention in days')
param logRetentionDays int = 30

@description('SQL admin login')
param sqlAdminLogin string = 'sqladminuser'

@description('SQL admin password')
@secure()
param sqlAdminPassword string

@description('Elastic pool DTU capacity')
param poolCapacityDtu int = 100

@description('Elastic pool max size in GB')
param poolMaxSizeGb int = 100

@description('Owner tag value')
param owner string = 'Data-Team'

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
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var sqlServerName = 'sql-${projectName}-${environment}-${resourceSuffix}'
var elasticPoolName = 'ep-${projectName}-${environment}-${resourceSuffix}'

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
// Azure SQL Server
// ---------------------------------------------------------------------------

// The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.
module sqlServerAvm 'br/public:avm/res/sql/server:0.23.2' = {
  name: 'avm-${uniqueString(deployment().name, sqlServerName, 'sqlServer')}'
  params: {
    auditSettings: {}
    name: sqlServerName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    administratorLogin: sqlAdminLogin
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
    enableTelemetry: enableAvmTelemetry
  }
}

resource sqlServer 'Microsoft.Sql/servers@2022-05-01-preview' existing = {
  name: sqlServerName
}

resource sqlFirewall 'Microsoft.Sql/servers/firewallRules@2022-05-01-preview' = {
  name: 'AllowAzureServices'
  parent: sqlServer
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ---------------------------------------------------------------------------
// Elastic Pool
// ---------------------------------------------------------------------------

resource elasticPool 'Microsoft.Sql/servers/elasticPools@2022-05-01-preview' = {
  name: elasticPoolName
  parent: sqlServer
  location: location
  tags: commonTags
  sku: {
    name: 'StandardPool'
    tier: 'Standard'
    capacity: poolCapacityDtu
  }
  properties: {
    maxSizeBytes: poolMaxSizeGb * 1073741824
    perDatabaseSettings: {
      minCapacity: 0
      maxCapacity: 50
    }
    licenseType: 'LicenseIncluded'
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ---------------------------------------------------------------------------
// Tenant databases in the elastic pool
// ---------------------------------------------------------------------------

resource dbTenantA 'Microsoft.Sql/servers/databases@2022-05-01-preview' = {
  name: 'sqldb-${projectName}-tenant-a'
  parent: sqlServer
  location: location
  tags: union(commonTags, { Tenant: 'A' })
  sku: {
    name: 'ElasticPool'
    tier: 'Standard'
  }
  properties: {
    elasticPoolId: elasticPool.id
  }
  dependsOn: [
    sqlServerAvm
  ]
}

resource dbTenantB 'Microsoft.Sql/servers/databases@2022-05-01-preview' = {
  name: 'sqldb-${projectName}-tenant-b'
  parent: sqlServer
  location: location
  tags: union(commonTags, { Tenant: 'B' })
  sku: {
    name: 'ElasticPool'
    tier: 'Standard'
  }
  properties: {
    elasticPoolId: elasticPool.id
  }
  dependsOn: [
    sqlServerAvm
  ]
}

resource dbTenantC 'Microsoft.Sql/servers/databases@2022-05-01-preview' = {
  name: 'sqldb-${projectName}-tenant-c'
  parent: sqlServer
  location: location
  tags: union(commonTags, { Tenant: 'C' })
  sku: {
    name: 'ElasticPool'
    tier: 'Standard'
  }
  properties: {
    elasticPoolId: elasticPool.id
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ---------------------------------------------------------------------------
// Diagnostic settings (master database)
// ---------------------------------------------------------------------------

resource sqlMasterDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-sql-${resourceSuffix}'
  scope: sqlServer
  properties: {
    workspaceId: logAnalytics.id
    metrics: [
      {
        category: 'Basic'
        enabled: true
      }
    ]
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output elasticPoolId string = elasticPool.id
output dbTenantAId string = dbTenantA.id
output dbTenantBId string = dbTenantB.id
output dbTenantCId string = dbTenantC.id
output logAnalyticsWorkspaceId string = logAnalytics.id
