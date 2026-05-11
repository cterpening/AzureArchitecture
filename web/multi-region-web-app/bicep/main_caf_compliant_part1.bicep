// Multi-Region Web App - CAF Compliant with Integrated Security Modules
// Integrates: Network Security Module + Key Vault Security Module + SQL Database Security Module
// Provides: Multi-region deployment with network segmentation, secrets management, and database security

targetScope = 'resourceGroup'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Prefix for all resource names')
param resourcePrefix string = 'mrweb'

@description('Primary Azure region')
param primaryLocation string = 'eastus'

@description('Secondary Azure region')
param secondaryLocation string = 'westus2'

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Production'
  Project: 'MultiRegionWebApp'
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
}

@description('Deployment environment (dev/staging/prod)')
@allowed(['dev', 'staging', 'prod'])
param deploymentEnvironment string = 'prod'

@description('Log Analytics retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

// Network Parameters
@description('VNet address space (primary region)')
param vnetAddressSpacePrimary string = '10.0.0.0/16'

@description('VNet address space (secondary region)')
param vnetAddressSpaceSecondary string = '10.1.0.0/16'

// Key Vault Parameters
@description('Enable purge protection for Key Vault')
param enableKeyVaultPurgeProtection bool = true

@description('Key Vault SKU tier')
@allowed(['standard', 'premium'])
param keyVaultSku string = deploymentEnvironment == 'prod' ? 'premium' : 'standard'

// SQL Database Parameters
@description('SQL Server admin username')
param sqlAdminUsername string = 'sqladmin'

@description('SQL Server admin password')
@secure()
param sqlAdminPassword string

@description('Azure AD admin login for SQL')
param sqlAadAdminLogin string

@description('Azure AD admin object ID for SQL')
param sqlAadAdminObjectId string

@description('Database name')
param databaseName string = 'AppDatabase'

@description('Database SKU')
@allowed(['Basic', 'S0', 'S1', 'S2', 'S3', 'P1', 'P2', 'P4'])
param databaseSku string = 'S1'

@description('Enable zone redundancy for databases')
param databaseZoneRedundant bool = true

@description('Enable geo-replication across regions')
param enableGeoReplication bool = true

@description('Enable SQL database auditing')
param enableSqlAuditing bool = true

@description('Storage account for SQL audit logs')
param sqlAuditStorageAccountId string = ''

// App Service Parameters
@description('App Service SKU')
@allowed(['B1', 'B2', 'B3', 'S1', 'S2', 'S3', 'P1v2', 'P2v2', 'P3v2'])
param appServiceSku string = 'S1'

@description('.NET version')
@allowed(['6.0', '7.0', '8.0'])
param dotnetVersion string = '8.0'

@description('Health check path')
param healthCheckPath string = '/health'

@description('Enable staging slots')
param enableStagingSlot bool = true

// Traffic Manager Parameters
@description('Traffic Manager profile name')
param trafficManagerProfileName string = '${resourcePrefix}-tm-${deploymentEnvironment}'

@description('Traffic Manager routing method')
@allowed(['Priority', 'Weighted', 'Performance', 'Geographic'])
param trafficManagerRoutingMethod string = 'Priority'

// Monitoring Parameters
@description('Alert email addresses')
param alertEmails array = []

// ============================================================================
// VARIABLES
// ============================================================================

var uniqueSuffix = uniqueString(resourceGroup().id)
var commonTags = union(tags, {
  Environment: deploymentEnvironment
  CreatedDate: utcNow('u')
})

var regions = [
  {
    name: 'primary'
    location: primaryLocation
    vnetAddressSpace: vnetAddressSpacePrimary
    priority: 1
  }
  {
    name: 'secondary'
    location: secondaryLocation
    vnetAddressSpace: vnetAddressSpaceSecondary
    priority: 2
  }
]

// ============================================================================
// RESOURCES: SHARED (Global)
// ============================================================================

// Log Analytics Workspace (shared across regions)
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: '${resourcePrefix}-law-${uniqueSuffix}'
  location: primaryLocation
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Traffic Manager Profile (global)
resource trafficManager 'Microsoft.Network/trafficmanagerprofiles@2022-04-01' = {
  name: trafficManagerProfileName
  location: 'global'
  tags: commonTags
  properties: {
    profileStatus: 'Enabled'
    trafficRoutingMethod: trafficManagerRoutingMethod
    dnsConfig: {
      relativeName: resourcePrefix
      ttl: 60
    }
    monitorConfig: {
      protocol: 'HTTPS'
      port: 443
      path: healthCheckPath
      intervalInSeconds: 30
      timeoutInSeconds: 10
      toleratedNumberOfFailures: 3
    }
    endpoints: []
  }
}

// Global Key Vault (shared secrets across regions)
resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: '${resourcePrefix}-kv-${uniqueSuffix}'
  location: primaryLocation
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: keyVaultSku
    }
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: enableKeyVaultPurgeProtection
    enableRbacAuthorization: true
    accessPolicies: []
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// Key Vault Diagnostics
resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${resourcePrefix}-kv-diagnostics'
  scope: keyVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'AuditEvent'
        enabled: true
        retentionPolicy: { enabled: true, days: 365 }
      }
    ]
  }
}

// ============================================================================
// RESOURCES: PER-REGION (Deployed in loop)
// ============================================================================

module regionResources 'region_module.bicep' = [for region in regions: {
  name: '${resourcePrefix}-${region.name}-deployment'
  params: {
    location: region.location
    regionName: region.name
    resourcePrefix: resourcePrefix
    deploymentEnvironment: deploymentEnvironment
    tags: commonTags

    // Network Module Parameters
    vnetAddressSpace: region.vnetAddressSpace
    logAnalyticsWorkspaceId: logAnalytics.id

    // SQL Database Module Parameters
    sqlAdminUsername: sqlAdminUsername
    sqlAdminPassword: sqlAdminPassword
    sqlAadAdminLogin: sqlAadAdminLogin
    sqlAadAdminObjectId: sqlAadAdminObjectId
    databaseName: databaseName
    databaseSku: databaseSku
    databaseZoneRedundant: databaseZoneRedundant
    enableSqlAuditing: enableSqlAuditing
    auditStorageAccountId: sqlAuditStorageAccountId

    // App Service Parameters
    appServiceSku: appServiceSku
    dotnetVersion: dotnetVersion
    healthCheckPath: healthCheckPath
    enableStagingSlot: enableStagingSlot

    // Key Vault Reference
    keyVaultId: keyVault.id
    keyVaultUri: keyVault.properties.vaultUri
  }
}]

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Resource Group name')
output resourceGroupName string = resourceGroup().name

@description('Traffic Manager FQDN')
output trafficManagerFqdn string = trafficManager.properties.fqdn

@description('Traffic Manager Profile ID')
output trafficManagerId string = trafficManager.id

@description('Primary region App Service URL')
output primaryAppServiceUrl string = regionResources[0].outputs.appServiceUrl

@description('Secondary region App Service URL')
output secondaryAppServiceUrl string = regionResources[1].outputs.appServiceUrl

@description('Key Vault URI')
output keyVaultUri string = keyVault.properties.vaultUri

@description('Log Analytics Workspace ID')
output logAnalyticsWorkspaceId string = logAnalytics.id

@description('Primary SQL Server FQDN')
output primarySqlServerFqdn string = regionResources[0].outputs.sqlServerFqdn

@description('Secondary SQL Server FQDN')
output secondarySqlServerFqdn string = regionResources[1].outputs.sqlServerFqdn
