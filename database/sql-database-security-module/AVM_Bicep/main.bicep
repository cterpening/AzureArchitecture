// CAF-Compliant SQL Database Security Module
// Purpose: Enterprise-grade SQL Database with auditing, threat detection, encryption, backups
// Pillars: Security, Reliability, Operational Excellence

targetScope = 'resourceGroup'

@description('Exact OIDC issuer of the AKS pricing workload. An empty value disables the profile.')
param refactorOidcIssuer string = ''

module pricing '../bicep/pricing-identity.bicep' = if (!empty(refactorOidcIssuer)) {
  name: 'pricing-${uniqueString(sqlServerName)}'
  params: {
    name: '${sqlServerName}-pricing'
    issuer: startsWith(refactorOidcIssuer, 'https://') && enablePrivateEndpoint && !empty(privateEndpointSubnetId) && !empty(vnetId)
      ? refactorOidcIssuer
      : fail('The pricing workload requires the HTTPS issuer, private SQL subnet and linked DNS.')
    location: location
    tags: commonTags
  }
}

output refactorContract object = empty(refactorOidcIssuer) ? {} : {
  sqlHost: sqlServer.properties.fullyQualifiedDomainName
  database: sqlDatabase.name
  clientId: pricing!.outputs.clientId
  principalId: pricing!.outputs.principalId
}

@description('Existing Cosmos DB account, API Management and Entra-protected commerce backends.')
param polyglot object = {}

module commerce '../bicep/polyglot.bicep' = if (!empty(polyglot)) {
  name: 'commerce-${uniqueString(deployment().name)}'
  params: { profile: polyglot }
}

// ============================================================================
// PARAMETERS
// ============================================================================

@description('SQL Server name')
param sqlServerName string

@description('SQL Database name')
param databaseName string = 'AppDatabase'

@description('Azure region')
param location string = resourceGroup().location

@description('Environment (dev/staging/prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('SQL Server admin username')
param sqlAdminUsername string

@description('SQL Server admin password')
@secure()
param sqlAdminPassword string

@description('Azure AD admin login')
param sqlAadAdminLogin string

@description('Azure AD admin object ID')
param sqlAadAdminObjectId string

@description('Database SKU (Basic, S0-S3, P1-P4)')
@allowed(['Basic', 'S0', 'S1', 'S2', 'S3', 'P1', 'P2', 'P4'])
param databaseSku string = 'S0'

@description('Database max size in GB')
param databaseMaxSizeGB int = 2

@description('Enable zone redundancy')
param enableZoneRedundancy bool = false

@description('Reserved for compatibility. This single-region module accepts false.')
@allowed([false])
param enableGeoReplication bool = false

@description('Reserved for compatibility. This single-region module accepts an empty value.')
@allowed([''])
param secondaryRegion string = ''

// Security Parameters
@description('Enable Advanced Threat Detection')
param enableThreatDetection bool = true

@description('Email for threat detection alerts')
param threatDetectionEmail string = ''

@description('Enable database auditing')
param enableAuditing bool = true

@description('Storage account for audit logs')
param auditStorageAccountId string = ''

@description('Enable private endpoint')
param enablePrivateEndpoint bool = true

@description('Subnet ID for private endpoint')
param privateEndpointSubnetId string = ''

@description('VNet ID for private DNS')
param vnetId string = ''

// Monitoring Parameters
@description('Log Analytics workspace ID')
param logAnalyticsWorkspaceId string = ''

@description('Enable diagnostic logging')
param enableDiagnostics bool = true

@description('Backup retention in days')
@minValue(7)
@maxValue(35)
param backupRetentionDays int = 30

@description('Long-term retention enabled')
param enableLongTermRetention bool = true

@description('Tags to apply')
param tags object = {}

@description('Value of the CreatedDate resource tag.')
param createdDate string = utcNow('u')

// ============================================================================
// VARIABLES
// ============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
  CreatedDate: createdDate
})

var auditToStorage = enableAuditing && !empty(auditStorageAccountId)
var auditToMonitor = enableAuditing && enableDiagnostics && !empty(logAnalyticsWorkspaceId)

var collation = 'SQL_Latin1_General_CP1_CI_AS'

// ============================================================================
// RESOURCES: SQL SERVER
// ============================================================================

// The SQL module writes the Default connection policy. Set connectionPolicy to the deployed value when adopting an existing server with a custom policy. A separate original auditing configuration stays in control.
module sqlServerAvm 'br/public:avm/res/sql/server:0.23.2' = {
  name: 'avm-${uniqueString(deployment().name, sqlServerName, 'sqlServer')}'
  params: {
    auditSettings: {}
    name: sqlServerName
    location: location
    tags: commonTags
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'User'
      login: sqlAadAdminLogin
      sid: sqlAadAdminObjectId
      tenantId: subscription().tenantId
      azureADOnlyAuthentication: false // Allow SQL auth for now, can enforce AAD-only later
    }
    publicNetworkAccess: enablePrivateEndpoint ? 'Disabled' : 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' existing = {
  name: sqlServerName
}

// ============================================================================
// RESOURCES: FIREWALL RULES
// ============================================================================

// Service endpoint access (if private endpoint not used)
resource sqlFirewallServiceEndpoint 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = if (!enablePrivateEndpoint) {
  parent: sqlServer
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ============================================================================
// RESOURCES: SQL DATABASE
// ============================================================================

resource sqlDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' = {
  parent: sqlServer
  name: databaseName
  location: location
  tags: commonTags
  sku: {
    name: databaseSku
  }
  properties: {
    collation: collation
    maxSizeBytes: databaseMaxSizeGB * 1024 * 1024 * 1024
    zoneRedundant: enableZoneRedundancy
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ============================================================================
// RESOURCES: TRANSPARENT DATA ENCRYPTION (TDE)
// ============================================================================

resource databaseTde 'Microsoft.Sql/servers/databases/transparentDataEncryption@2023-05-01-preview' = {
  parent: sqlDatabase
  name: 'current'
  properties: {
    state: 'Enabled'
  }
}

// ============================================================================
// RESOURCES: SQL SERVER AUDITING (CRITICAL)
// ============================================================================

resource sqlServerAuditing 'Microsoft.Sql/servers/auditingSettings@2023-05-01-preview' = if (auditToStorage || auditToMonitor) {
  parent: sqlServer
  name: 'default'
  properties: {
    state: 'Enabled'
    storageEndpoint: auditToStorage
      ? 'https://${last(split(auditStorageAccountId, '/'))}.blob.${az.environment().suffixes.storage}'
      : null
    storageAccountAccessKey: auditToStorage ? listKeys(auditStorageAccountId, '2023-01-01').keys[0].value : null
    retentionDays: backupRetentionDays
    auditActionsAndGroups: [
      'SUCCESSFUL_DATABASE_AUTHENTICATION_GROUP'
      'FAILED_DATABASE_AUTHENTICATION_GROUP'
      'BATCH_COMPLETED_GROUP'
      'STATEMENT_COMPLETED_GROUP'
    ]
    isStorageSecondaryKeyInUse: false
    isAzureMonitorTargetEnabled: auditToMonitor
    queueDelayMs: 4000
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ============================================================================
// RESOURCES: ADVANCED THREAT DETECTION (CRITICAL)
// ============================================================================

resource sqlServerThreatDetection 'Microsoft.Sql/servers/securityAlertPolicies@2023-05-01-preview' = if (enableThreatDetection) {
  parent: sqlServer
  name: 'default'
  properties: {
    state: 'Enabled'
    disabledAlerts: []
    emailAddresses: !empty(threatDetectionEmail) ? [threatDetectionEmail] : []
    emailAccountAdmins: true
    retentionDays: 30
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ============================================================================
// RESOURCES: BACKUP POLICY
// ============================================================================

resource backupShortTermRetention 'Microsoft.Sql/servers/databases/backupShortTermRetentionPolicies@2023-05-01-preview' = {
  parent: sqlDatabase
  name: 'default'
  properties: {
    retentionDays: databaseSku == 'Basic' ? min(backupRetentionDays, 7) : backupRetentionDays
    diffBackupIntervalInHours: 24
  }
}

resource backupLongTermRetention 'Microsoft.Sql/servers/databases/backupLongTermRetentionPolicies@2023-05-01-preview' = if (enableLongTermRetention && environment == 'prod') {
  parent: sqlDatabase
  name: 'default'
  properties: {
    weeklyRetention: 'P4W' // 4 weeks
    monthlyRetention: 'P12M' // 12 months
    yearlyRetention: 'P7Y' // 7 years
    weekOfYear: 1
  }
}

// ============================================================================
// RESOURCES: DIAGNOSTIC LOGGING (CRITICAL)
// ============================================================================

resource masterDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' existing = {
  parent: sqlServer
  name: 'master'
  dependsOn: [
    sqlServerAvm
  ]
}

resource sqlServerDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (auditToMonitor) {
  name: '${sqlServerName}-diagnostics'
  scope: masterDatabase
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'SQLSecurityAuditEvents'
        enabled: true
      }
    ]
  }
}

resource sqlDatabaseDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableDiagnostics && !empty(logAnalyticsWorkspaceId)) {
  name: '${databaseName}-diagnostics'
  scope: sqlDatabase
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'SQLInsights'
        enabled: true
      }
      {
        category: 'AutomaticTuning'
        enabled: true
      }
      {
        category: 'QueryStoreRuntimeStatistics'
        enabled: true
      }
      {
        category: 'QueryStoreWaitStatistics'
        enabled: true
      }
      {
        category: 'Errors'
        enabled: true
      }
      {
        category: 'DatabaseWaitStatistics'
        enabled: true
      }
      {
        category: 'Timeouts'
        enabled: true
      }
      {
        category: 'Blocks'
        enabled: true
      }
      {
        category: 'Deadlocks'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Basic'
        enabled: true
        timeGrain: 'PT1M'
      }
    ]
  }
}

// ============================================================================
// RESOURCES: PRIVATE ENDPOINT (NETWORK ISOLATION)
// ============================================================================

resource sqlPrivateEndpoint 'Microsoft.Network/privateEndpoints@2023-05-01' = if (enablePrivateEndpoint && !empty(privateEndpointSubnetId)) {
  name: 'pe-${sqlServerName}'
  location: location
  tags: commonTags
  properties: {
    subnet: {
      id: privateEndpointSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'sql-connection'
        properties: {
          privateLinkServiceId: sqlServer.id
          groupIds: ['sqlServer']
        }
      }
    ]
  }
  dependsOn: [
    sqlServerAvm
  ]
}

// ============================================================================
// RESOURCES: PRIVATE DNS ZONE
// ============================================================================

resource privateDnsZone 'Microsoft.Network/privateDnsZones@2020-06-01' = if (enablePrivateEndpoint && !empty(vnetId)) {
  name: 'privatelink${az.environment().suffixes.sqlServerHostname}'
  location: 'global'
  tags: commonTags
}

resource dnsZoneLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = if (enablePrivateEndpoint && !empty(vnetId)) {
  parent: privateDnsZone
  name: 'link-${environment}'
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: vnetId
    }
  }
}

resource dnsGroupConfig 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-05-01' = if (enablePrivateEndpoint && !empty(privateEndpointSubnetId) && !empty(vnetId)) {
  parent: sqlPrivateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'config'
        properties: {
          privateDnsZoneId: privateDnsZone.id
        }
      }
    ]
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('SQL Server ID')
output sqlServerId string = sqlServer.id

@description('SQL Server name')
output sqlServerName string = sqlServer.name

@description('SQL Server FQDN')
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName

@description('SQL Database ID')
output sqlDatabaseId string = sqlDatabase.id

@description('SQL Database name')
output sqlDatabaseName string = sqlDatabase.name

@description('Private endpoint ID')
output privateEndpointId string = enablePrivateEndpoint && !empty(privateEndpointSubnetId) ? sqlPrivateEndpoint.id : ''

@description('Private DNS zone ID')
output privateDnsZoneId string = enablePrivateEndpoint && !empty(vnetId) ? privateDnsZone.id : ''
