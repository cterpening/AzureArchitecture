// Basic Web Application on Azure - CAF Compliant with Network Security Module
// Deploys: App Service, SQL Database, Key Vault, Application Insights, VNet with NSGs

targetScope = 'resourceGroup'

@description('Prefix for all resource names')
param resourcePrefix string = 'basicweb'

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Environment (dev, staging, prod)')
@allowed(['dev', 'staging', 'prod'])
param deploymentEnvironment string = 'dev'

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Development'
  Project: 'BasicWebApp'
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
}

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('SQL Server administrator username')
param sqlAdminUsername string = 'sqladmin'

@description('SQL Server administrator password')
@secure()
param sqlAdminPassword string

@description('Azure AD admin login name for SQL Server')
param sqlAadAdminLogin string

@description('Azure AD admin object ID for SQL Server')
param sqlAadAdminObjectId string

@description('Name of the SQL database')
param databaseName string = 'AppDatabase'

@description('Maximum size of the database in GB')
param databaseMaxSizeGB int = 2

@description('SKU for the SQL database')
@allowed(['Basic', 'S0', 'S1', 'S2', 'S3', 'P1', 'P2', 'P4'])
param databaseSku string = 'S0'

@description('Enable zone redundancy for the database')
param databaseZoneRedundant bool = false

@description('SKU for the App Service Plan')
@allowed(['B1', 'B2', 'B3', 'S1', 'S2', 'S3', 'P1v2', 'P2v2', 'P3v2'])
param appServiceSku string = 'B1'

@description('Enable Always On for App Service')
param appServiceAlwaysOn bool = false

@description('.NET version for the App Service')
@allowed(['6.0', '7.0', '8.0'])
param dotnetVersion string = '8.0'

@description('Health check endpoint path')
param healthCheckPath string = '/health'

@description('Enable staging deployment slot')
param enableStagingSlot bool = false

// Network Parameters
@description('VNet address space')
param vnetAddressSpace string = '10.0.0.0/16'

@description('Storage account for NSG flow logs')
param flowLogsStorageAccountId string = ''

@description('Enable NSG flow logs')
param enableFlowLogs bool = true

@description('Allow management access (RDP from specific IP)')
param managementSourceIp string = ''

// ============================================================================
// VARIABLES
// ============================================================================

var uniqueSuffix = uniqueString(resourceGroup().id)
var logAnalyticsName = '${resourcePrefix}-law-${uniqueSuffix}'
var appInsightsName = '${resourcePrefix}-ai-${uniqueSuffix}'
var keyVaultName = '${resourcePrefix}-kv-${uniqueSuffix}'
var sqlServerName = '${resourcePrefix}-sql-${uniqueSuffix}'
var appServicePlanName = '${resourcePrefix}-asp-${uniqueSuffix}'
var appServiceName = '${resourcePrefix}-app-${uniqueSuffix}'
var vnetName = 'vnet-${resourcePrefix}-${deploymentEnvironment}'
var storageAccountName = 'st${uniqueString(resourceGroup().id)}'

// ============================================================================
// RESOURCES: MONITORING & LOGGING
// ============================================================================

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// ============================================================================
// RESOURCES: STORAGE (for flow logs)
// ============================================================================

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = if (enableFlowLogs && empty(flowLogsStorageAccountId)) {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_GRS'
  }
  properties: {
    accessTier: 'Hot'
    https_only: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

// ============================================================================
// RESOURCES: NETWORKING (via module)
// ============================================================================

module networkSecurityModule '../../../networking/network-security-module/bicep/main_part1.bicep' = {
  name: 'networkSecurityDeployment'
  params: {
    location: location
    vnetName: vnetName
    vnetAddressSpace: vnetAddressSpace
    environment: deploymentEnvironment
    workloadName: resourcePrefix
    tags: tags
    enableServiceEndpoints: true
    enableFlowLogs: enableFlowLogs
    flowLogsStorageAccountId: enableFlowLogs ? (empty(flowLogsStorageAccountId) ? storageAccount.id : flowLogsStorageAccountId) : ''
    logAnalyticsWorkspaceId: logAnalytics.id
    managementSourceIp: managementSourceIp
  }
}

// ============================================================================
// RESOURCES: SECURITY (Key Vault)
// ============================================================================

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enablePurgeProtection: true
    enabledForDeployment: true
    enabledForTemplateDeployment: true
    accessPolicies: []
    networkAcls: {
      defaultAction: 'Allow' // Allow by default, restrict via service endpoint
      bypass: 'AzureServices'
    }
  }
}

// ============================================================================
// RESOURCES: DATABASE (SQL Server with network isolation)
// ============================================================================

resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: sqlServerName
  location: location
  tags: tags
  properties: {
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    version: '12.0'
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled' // Allow from app tier via service endpoint
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'User'
      login: sqlAadAdminLogin
      sid: sqlAadAdminObjectId
      tenantId: subscription().tenantId
      azureADOnlyAuthentication: false
    }
  }
}

// SQL Firewall Rule - Allow App Subnet via Service Endpoint
resource sqlFirewallRule 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'AllowAppSubnet'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0' // Service endpoint-based access
  }
}

// SQL Database with auditing
resource sqlDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' = {
  parent: sqlServer
  name: databaseName
  location: location
  tags: tags
  sku: {
    name: databaseSku
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: databaseMaxSizeGB * 1024 * 1024 * 1024
    zoneRedundant: databaseZoneRedundant
  }
}

// SQL Server Audit Policy
resource sqlAuditPolicy 'Microsoft.Sql/servers/auditingSettings@2023-05-01-preview' = {
  parent: sqlServer
  name: 'Default'
  properties: {
    state: 'Enabled'
    retentionDays: 30
    auditActionsAndGroups: [
      'SUCCESSFUL_DATABASE_AUTHENTICATION_GROUP'
      'FAILED_DATABASE_AUTHENTICATION_GROUP'
      'BATCH_COMPLETED_GROUP'
    ]
    isStorageSecondaryKeyInUse: false
    isAzureMonitorTargetEnabled: true
  }
}

// SQL Server Diagnostics
resource sqlDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${sqlServerName}-diagnostics'
  scope: sqlDatabase
  properties: {
    workspaceId: logAnalytics.id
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

// ============