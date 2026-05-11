// Per-Region Module for Multi-Region Web App
// Deploys: Network + App Service + SQL Database (integrated with global Key Vault)

targetScope = 'resourceGroup'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Azure region for this deployment')
param location string

@description('Region name (primary/secondary)')
param regionName string

@description('Resource prefix')
param resourcePrefix string

@description('Deployment environment')
param deploymentEnvironment string

@description('Tags')
param tags object

// Network
@description('VNet address space')
param vnetAddressSpace string

@description('Log Analytics workspace ID')
param logAnalyticsWorkspaceId string

// SQL Database
@description('SQL admin username')
param sqlAdminUsername string

@description('SQL admin password')
@secure()
param sqlAdminPassword string

@description('SQL AAD admin login')
param sqlAadAdminLogin string

@description('SQL AAD admin object ID')
param sqlAadAdminObjectId string

@description('Database name')
param databaseName string

@description('Database SKU')
param databaseSku string

@description('Enable zone redundancy')
param databaseZoneRedundant bool

@description('Enable auditing')
param enableSqlAuditing bool

@description('Audit storage account ID')
param auditStorageAccountId string

// App Service
@description('App Service SKU')
param appServiceSku string

@description('.NET version')
param dotnetVersion string

@description('Health check path')
param healthCheckPath string

@description('Enable staging slot')
param enableStagingSlot bool

// Key Vault
@description('Key Vault ID')
param keyVaultId string

@description('Key Vault URI')
param keyVaultUri string

// ============================================================================
// VARIABLES
// ============================================================================

var uniqueSuffix = uniqueString(resourceGroup().id)
var abbreviation = substring(location, 0, 3)  // e.g., 'eas' for eastus

// ============================================================================
// RESOURCES: NETWORKING (Network Security Module pattern)
// ============================================================================

resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: '${resourcePrefix}-vnet-${regionName}-${abbreviation}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'web-subnet'
        properties: {
          addressPrefix: cidrSubnet(vnetAddressSpace, 24, 0)
        }
      }
      {
        name: 'app-subnet'
        properties: {
          addressPrefix: cidrSubnet(vnetAddressSpace, 24, 1)
        }
      }
      {
        name: 'data-subnet'
        properties: {
          addressPrefix: cidrSubnet(vnetAddressSpace, 24, 2)
        }
      }
    ]
  }
}

// Network Security Groups
resource nsgWeb 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: '${resourcePrefix}-nsg-web-${regionName}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowHTTPSInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowHTTPInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource nsgData 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: '${resourcePrefix}-nsg-data-${regionName}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowSQLFromApp'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: cidrSubnet(vnetAddressSpace, 24, 1)
          destinationAddressPrefix: cidrSubnet(vnetAddressSpace, 24, 2)
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
        }
      }
    ]
  }
}

// ============================================================================
// RESOURCES: SQL DATABASE (SQL Database Security Module pattern)
// ============================================================================

resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: '${resourcePrefix}-sql-${regionName}-${abbreviation}-${uniqueSuffix}'
  location: location
  tags: tags
  properties: {
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    version: '12.0'
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled'  // Allow within VNet
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'User'
      login: sqlAadAdminLogin
      sid: sqlAadAdminObjectId
      tenantId: subscription().tenantId
    }
  }
}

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
    zoneRedundant: databaseZoneRedundant
  }
}

// SQL Server Auditing
resource sqlAuditing 'Microsoft.Sql/servers/auditingSettings@2023-05-01-preview' = if (enableSqlAuditing) {
  parent: sqlServer
  name: 'default'
  properties: {
    state: 'Enabled'
    retentionDays: 30
    auditActionsAndGroups: [
      'SUCCESSFUL_DATABASE_AUTHENTICATION_GROUP'
      'FAILED_DATABASE_AUTHENTICATION_GROUP'
      'BATCH_COMPLETED_GROUP'
    ]
    isAzureMonitorTargetEnabled: true
  }
}

// SQL Diagnostics
resource sqlDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${databaseName}-diagnostics'
  scope: sqlDatabase
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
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
    ]
  }
}

// ============================================================================
// RESOURCES: APP SERVICE (with VNet Integration)
// ============================================================================

resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: '${resourcePrefix}-asp-${regionName}-${abbreviation}'
  location: location
  tags: tags
  sku: {
    name: appServiceSku
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

resource appService 'Microsoft.Web/sites@2023-01-01' = {
  name: '${resourcePrefix}-app-${regionName}-${abbreviation}-${uniqueSuffix}'
  location: location
  tags: tags
  kind: 'app,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    virtualNetworkSubnetId: '${vnet.id}/subnets/app-subnet'
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'DOTNETCORE|${dotnetVersion}'
      healthCheckPath: healthCheckPath
      appSettings: [
        {
          name: 'KeyVaultUri'
          value: keyVaultUri
        }
      ]
    }
  }
}

// App Service Diagnostics
resource appDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${appService.name}-diagnostics'
  scope: appService
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'AppServiceHTTPLogs'
        enabled: true
      }
      {
        category: 'AppServiceAppLogs'
        enabled: true
      }
    ]
  }
}

// Grant App Service access to Key Vault
resource kvRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: resourceGroup()
  name: guid(keyVaultId, appService.identity.principalId, 'SecretsUser')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
    principalId: appService.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// OUTPUTS
// ===================================================================