// CAF-Compliant SQL Database Security Module
// Purpose: Enterprise-grade SQL Database with auditing, threat detection, encryption, backups
// Pillars: Security, Reliability, Operational Excellence

targetScope = 'resourceGroup'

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

@description('Enable geo-replication (requires secondary region)')
param enableGeoReplication bool = false

@description('Secondary region for geo-replication')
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

// ============================================================================
// VARIABLES
// ============================================================================

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
  CreatedDate: utcNow('u')
})

var collation = 'SQL_Latin1_General_CP1_CI_AS'

// ============================================================================
// RESOURCES: SQL SERVER
// ============================================================================

resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: sqlServerName
  location: location
  tags: commonTags
  properties: {
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    version: '12.0'
    minimalTlsVersion: '1.2'

    // Azure AD Admin
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'User'
      login: sqlAadAdminLogin
      sid: sqlAadAdminObjectId
      tenantId: subscription().tenantId
      azureADOnlyAuthentication: false  // Allow SQL auth for now, can enforce AAD-only later
    }

    // Public Access (will be restricted via firewall and private endpoint)
    publicNetworkAccess: enablePrivateEndpoint ? 'Disabled' : 'Enabled'
  }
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

    // High Availability
    highAvailabilityReplicaCount: environment == 'prod' ? 2 : 0
  }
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

resource sqlServerAuditing 'Microsoft.Sql/servers/auditingSettings@2023-05-01-preview' = if (enableAuditing && !empty(auditStorageAccountId)) {
  parent: sqlServer
  name: 'default'
  properties: {
    state: 'Enabled'
    storageEndpoint: 'https://${last(split(auditStorageAccountId, '/'))}.blob.core.windows.net'
    storageAccountAccessKey: '' // Note: Requires Storage Account Key - consider managed identity in future
    retentionDays: backupRetentionDays
    auditActionsAndGroups: [
      'SUCCESSFUL_DATABASE_AUTHENTICATION_GROUP'
      'FAILED_DATABASE_AUTHENTICATION_GROUP'
      'BATCH_COMPLETED_GROUP'
      'STATEMENT_COMPLETED_GROUP'
    ]
    isStorageSecondaryKeyInUse: false
    isAzureMonitorTargetEnabled: true
    queueDelayMs: 4000
  }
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
    emailNotificationAdmins: true
    retentionDays: 30
  }
}

// ============================================================================
// RESOURCES: BACKUP POLICY
// ============================================================================

resource backupShortTermRetention 'Microsoft.Sql/servers/databases/backupShortTermRetentionPolicies@2023-05-01-preview' = {
  parent: sqlDatabase
  name: 'default'
  properties: {
    retentionDays: backupRetentionDays
    diffBackupIntervalInHours: 24
  }
}

resource backupLongTermRetention 'Microsoft.Sql/servers/databases/backupLongTermRetentionPolicies@2023-05-01-preview' = if (enableLongTermRetention && environment == 'prod') {
  parent: sqlDatabase
  name: 'default'
  properties: {
    weeklyRetention: 'PT4W'      // 4 weeks
    monthlyRetention: 'PT12M'    // 12 months
    yearlyRetention: 'PT7Y'      // 7 years
    weekOfYear: 1
  }
}

// ============================================================================
// RESOURCES: DIAGNOSTIC LOGGING (CRITICAL)
// ============================================================================

resource sqlServerDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableDiagnostics && !empty(logAnalyticsWorkspaceId)) {
  name: '${sqlServerName}-diagnostics'
  scope: sqlServer
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'SQLSecurityAuditEvents'
        enabled: true
      }
      {
        category: 'SQLInsights'
        enabled: true
      }
      {
        category: 'AutomaticTuning'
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
        category: 'Aut